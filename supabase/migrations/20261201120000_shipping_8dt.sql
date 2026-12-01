-- Flat 8 TND delivery fee on every order.

create or replace function public.checkout(
  p_idempotency_key  text,
  p_items            jsonb,
  p_customer_email   text,
  p_customer_phone   text,
  p_shipping_address jsonb
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
  -- Cash on delivery: flat 8 TND shipping, decided here, not by the client.
  shipping_cost   constant numeric(12,3) := 8;
  -- Guest abuse limit (orders reserve stock): per phone or e-mail per hour.
  guest_hourly_limit constant integer := 3;
  current_profile uuid := auth.uid();
  v_email   text := lower(btrim(coalesce(p_customer_email, '')));
  v_phone   text := regexp_replace(coalesce(p_customer_phone, ''), '[\s().-]', '', 'g');
  v_address jsonb;
  v_items   jsonb;
  v_hash    text;
  v_token   text;
  v_token_hash text;
  created   public.orders;
begin
  if current_profile is not null then
    -- Account orders always use the account e-mail.
    select lower(u.email) into v_email from auth.users u where u.id = current_profile;
  end if;

  if v_email is null or length(v_email) > 254
     or v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'Adresse e-mail invalide' using errcode = '22023';
  end if;
  if v_phone ~ '^00216' then
    v_phone := '+216' || substr(v_phone, 6);
  end if;
  if v_phone !~ '^(\+216)?[0-9]{8}$' then
    raise exception 'Téléphone invalide (format tunisien attendu)' using errcode = '22023';
  end if;
  if p_shipping_address is null or jsonb_typeof(p_shipping_address) <> 'object'
     or length(btrim(coalesce(p_shipping_address->>'recipient_name', ''))) not between 1 and 160
     or length(btrim(coalesce(p_shipping_address->>'address_line', ''))) not between 1 and 255
     or length(btrim(coalesce(p_shipping_address->>'governorate', ''))) > 100
     or length(btrim(coalesce(p_shipping_address->>'city', ''))) > 100
     or coalesce(nullif(btrim(p_shipping_address->>'postal_code'), ''), '0000') !~ '^[0-9]{4}$' then
    raise exception 'Adresse de livraison invalide' using errcode = '22023';
  end if;
  -- Keep only known keys.
  v_address := jsonb_strip_nulls(jsonb_build_object(
    'recipient_name', btrim(p_shipping_address->>'recipient_name'),
    'phone', v_phone,
    'address_line', btrim(p_shipping_address->>'address_line'),
    'governorate', nullif(btrim(p_shipping_address->>'governorate'), ''),
    'city', nullif(btrim(p_shipping_address->>'city'), ''),
    'postal_code', nullif(btrim(p_shipping_address->>'postal_code'), '')
  ));

  if p_items is null or jsonb_typeof(p_items) <> 'array'
     or jsonb_array_length(p_items) not between 1 and 50 then
    raise exception 'Le panier est vide ou trop grand' using errcode = '22023';
  end if;
  begin
    select jsonb_agg(jsonb_build_object(
             'variant_id', (value->>'variant_id')::uuid,
             'quantity', (value->>'quantity')::integer))
      into v_items
    from jsonb_array_elements(p_items);
  exception when others then
    raise exception 'Invalid order request' using errcode = '22023';
  end;

  v_hash := encode(extensions.digest(convert_to(jsonb_build_object(
    'items', v_items, 'email', v_email, 'phone', v_phone,
    'address', v_address, 'shipping', shipping_cost)::text, 'UTF8'), 'sha256'), 'hex');

  if current_profile is null then
    if (select count(*) from public.orders o
        where o.profile_id is null
          and o.created_at > now() - interval '1 hour'
          and (o.customer_phone = v_phone or o.customer_email = v_email)
          and not exists (
            select 1 from public.idempotency_keys k
            where k.order_id = o.id and k.profile_id is null
              and k.idempotency_key = p_idempotency_key)
       ) >= guest_hourly_limit then
      raise exception 'Trop de commandes récentes pour ce contact, réessayez plus tard'
        using errcode = '22023';
    end if;
    v_token := translate(encode(extensions.gen_random_bytes(24), 'base64'), '+/', '-_');
    v_token_hash := encode(extensions.digest(convert_to(v_token, 'UTF8'), 'sha256'), 'hex');
  end if;

  created := public.place_order_internal(
    current_profile,
    v_token_hash,
    case when current_profile is null then now() + interval '30 days' end,
    p_idempotency_key, v_hash, v_items, v_email, v_phone, v_address, shipping_cost
  );

  return (to_jsonb(created)
      - 'guest_access_token_hash' - 'guest_token_expires_at' - 'guest_access_revoked_at')
    || jsonb_build_object(
      'order_items', coalesce((select jsonb_agg(to_jsonb(i) order by i.product_name_snapshot)
                               from public.order_items i where i.order_id = created.id), '[]'::jsonb),
      -- An idempotent replay returns the first order, whose token is unknown here.
      'guest_access_token', case
        when current_profile is null and created.guest_access_token_hash = v_token_hash then v_token
      end
    );
end;
$$;

revoke all on function public.checkout(text, jsonb, text, text, jsonb) from public;
grant execute on function public.checkout(text, jsonb, text, text, jsonb) to anon, authenticated;
