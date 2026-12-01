import { useEffect, useMemo, useState } from 'react'
import { motion, useReducedMotion } from 'framer-motion'
import { useNavigate } from 'react-router-dom'
import LoadingSpinner from '../components/LoadingSpinner.jsx'
import ImageWithFallback from '../components/ImageWithFallback.jsx'
import { getProducts } from '../services/productService.js'
import { resolveImageUrl } from '../services/imageService.js'

const brandsCatalog = [
  { name: 'Vozol', slug: 'vozol', logo: '/brands/vozol.png' },
  { name: 'Wotofo', slug: 'wotofo', logo: '/brands/wotofo.png' },
  { name: 'Mazaya Deep Cloud', slug: 'mazaya-deep-cloud', logo: '/brands/mazaya.png' },
  { name: 'Al Fakher', slug: 'al-fakher', logo: '/brands/al-fakher.png' },
  { name: 'Lequide', slug: 'lequide', logo: '/brands/refillo.png' },
  { name: 'Refillo', slug: 'refillo', logo: '/brands/refillo.png' },
  { name: 'Crown Bar', slug: 'crown-bar', logo: '/brands/crown-bar.png' },
  { name: 'AL-WAHA Rocket 250K', slug: 'al-waha-rocket-250k', logo: '/brands/crown-bar.png' },
]

function BrandsPage() {
  const navigate = useNavigate()
  const reduceMotion = useReducedMotion()
  const [products, setProducts] = useState([])
  const [status, setStatus] = useState('loading')
  const [error, setError] = useState('')

  useEffect(() => {
    let active = true
    getProducts('page_size=100')
      .then((response) => {
        if (!active) return
        setProducts(response.data || response || [])
        setStatus('ready')
      })
      .catch((requestError) => {
        if (!active) return
        setError(requestError.message || 'Impossible de charger les marques.')
        setStatus('error')
      })
    return () => {
      active = false
    }
  }, [])

  const brands = useMemo(() => brandsCatalog.map((brand) => {
    const matching = products.filter((product) => {
      const productBrand = product.brands?.name || product.brand?.name || product.brand_name || ''
      return productBrand.toLowerCase() === brand.name.toLowerCase()
    })
    const brandImage = matching.map((product) => product.brands?.image_path || product.brand?.image_path).find(Boolean)
    return {
      ...brand,
      logo: brandImage ? resolveImageUrl(brandImage) : brand.logo,
      count: matching.length,
    }
  }), [products])

  if (status === 'loading') return <LoadingSpinner />
  if (status === 'error') return <p className="notice notice-error" role="alert">{error}</p>

  return (
    <section className="brands-page">
      <div className="page-heading">
        <div>
          <span className="eyebrow eyebrow-dark">Marques</span>
          <h1>Nos marques</h1>
          <p>Choisissez une marque pour découvrir ses produits.</p>
        </div>
        <span className="count-pill">{brands.length}</span>
      </div>

      <div className="brand-showcase">
        {brands.map((brand, index) => (
          <motion.button
            type="button"
            className="brand-showcase-card"
            key={brand.slug}
            onClick={() => navigate(`/products?brand=${encodeURIComponent(brand.slug)}`)}
            initial={reduceMotion ? false : { opacity: 0, y: 16 }}
            whileInView={{ opacity: 1, y: 0 }}
            whileHover={reduceMotion ? undefined : { y: -4 }}
            whileTap={reduceMotion ? undefined : { scale: 0.98 }}
            viewport={{ once: true, margin: '-60px' }}
            transition={{ duration: 0.45, delay: index * 0.06, ease: [0.22, 1, 0.36, 1] }}
          >
            <ImageWithFallback
              className="brand-showcase-image"
              src={brand.logo}
              alt={brand.name}
              fallbackClassName="brand-showcase-image brand-showcase-fallback"
              fallbackLabel={`Logo ${brand.name}`}
            />
            <strong>{brand.name}</strong>
            <span>{brand.count} produit{brand.count > 1 ? 's' : ''}</span>
          </motion.button>
        ))}
      </div>
    </section>
  )
}

export default BrandsPage
