/**
 * GeoAI Pro - Advanced Data Collector Bookmarklet
 * Collects comprehensive data from map service pages
 */

(function() {
  'use strict';

  // Configuration
  const API_URL = 'http://localhost:3002/api/v1/probes';
  
  // Data collection object
  const collectedData = {
    timestamp: new Date().toISOString(),
    url: window.location.href,
    title: document.title,
    userAgent: navigator.userAgent,
    viewport: {
      width: window.innerWidth,
      height: window.innerHeight
    }
  };

  // ==========================================
  // 1. COLLECT FULL PAGE DATA
  // ==========================================
  
  // Full HTML content
  collectedData.fullHTML = document.documentElement.innerHTML;
  
  // Full text content (rendered)
  collectedData.fullText = document.body.innerText || document.body.textContent;
  
  // Body HTML only
  collectedData.bodyHTML = document.body.innerHTML;
  
  // ==========================================
  // 2. COLLECT METADATA
  // ==========================================
  
  collectedData.metadata = {
    description: getMetaContent('description'),
    keywords: getMetaContent('keywords'),
    author: getMetaContent('author'),
    ogTitle: getMetaContent('og:title'),
    ogDescription: getMetaContent('og:description'),
    ogImage: getMetaContent('og:image'),
    canonical: getLinkHref('canonical'),
    favicon: getFavicon()
  };
  
  // ==========================================
  // 3. COLLECT ALL IMAGES
  // ==========================================
  
  collectedData.images = Array.from(document.images).map(img => ({
    src: img.src,
    alt: img.alt,
    width: img.naturalWidth,
    height: img.naturalHeight,
    isVisible: isElementVisible(img)
  })).filter(img => img.src && !img.src.startsWith('data:'));
  
  // ==========================================
  // 4. COLLECT ALL LINKS
  // ==========================================
  
  collectedData.links = Array.from(document.links).map(link => ({
    href: link.href,
    text: link.innerText?.trim(),
    title: link.title,
    isExternal: isExternalLink(link.href)
  })).filter(link => link.href && link.href.startsWith('http'));
  
  // ==========================================
  // 5. MAP-SPECIFIC DATA EXTRACTION
  // ==========================================
  
  const mapProvider = detectMapProvider();
  collectedData.mapProvider = mapProvider;
  
  if (mapProvider === 'yandex') {
    collectedData.extracted = extractYandexData();
  } else if (mapProvider === 'google') {
    collectedData.extracted = extractGoogleData();
  } else {
    collectedData.extracted = extractGenericData();
  }
  
  // ==========================================
  // 6. STRUCTURED DATA (JSON-LD, Microdata)
  // ==========================================
  
  collectedData.structuredData = extractStructuredData();
  
  // ==========================================
  // 7. OPEN GRAPH DATA
  // ==========================================
  
  collectedData.openGraph = extractOpenGraph();
  
  // ==========================================
  // HELPER FUNCTIONS
  // ==========================================
  
  function getMetaContent(name) {
    const meta = document.querySelector(`meta[name="${name}"], meta[property="${name}"]`);
    return meta ? meta.content : null;
  }
  
  function getLinkHref(rel) {
    const link = document.querySelector(`link[rel="${rel}"]`);
    return link ? link.href : null;
  }
  
  function getFavicon() {
    const favicon = document.querySelector('link[rel="icon"], link[rel="shortcut icon"]');
    return favicon ? favicon.href : null;
  }
  
  function isElementVisible(el) {
    const rect = el.getBoundingClientRect();
    return rect.width > 0 && rect.height > 0 && rect.top < window.innerHeight;
  }
  
  function isExternalLink(href) {
    try {
      const url = new URL(href);
      return url.hostname !== window.location.hostname;
    } catch {
      return false;
    }
  }
  
  function detectMapProvider() {
    const url = window.location.href;
    if (url.includes('yandex.ru/maps') || url.includes('yandex.com/maps')) return 'yandex';
    if (url.includes('google.com/maps') || url.includes('maps.google.com')) return 'google';
    return 'unknown';
  }
  
  // ==========================================
  // YANDEX MAPS EXTRACTION - FULL DATA
  // ==========================================
  
  function extractYandexData() {
    const data = {
      name: null,
      address: null,
      category: null,
      rating: null,
      reviewCount: null,
      phone: null,
      website: null,
      email: null,
      hours: null,
      coordinates: null,
      description: null,
      features: [],
      photos: [],
      reviews: [],
      prices: [],
      socialLinks: []
    };
    
    // Try multiple selectors for each field
    const selectors = {
      name: [
        'h1[class*="title"]',
        '[class*="card-title"]',
        '[class*="org-title"]',
        'h1'
      ],
      address: [
        '[class*="address"]',
        '[itemprop="address"]',
        '[class*="location"]'
      ],
      category: [
        '[class*="category"]',
        '[class*="rubrics"]',
        '[class*="type"]'
      ],
      rating: [
        '[class*="rating"] [class*="value"]',
        '[class*="rating-value"]',
        '[itemprop="ratingValue"]'
      ],
      reviewCount: [
        '[class*="reviews-count"]',
        '[class*="rating"] [class*="count"]',
        '[itemprop="reviewCount"]'
      ],
      phone: [
        '[itemprop="telephone"]',
        '[class*="phone"]',
        'a[href^="tel:"]'
      ],
      website: [
        '[itemprop="url"]',
        '[class*="website"] a',
        'a[data-type="website"]'
      ],
      email: [
        'a[href^="mailto:"]',
        '[class*="email"]'
      ],
      hours: [
        '[itemprop="openingHours"]',
        '[class*="hours"]',
        '[class*="schedule"]',
        '[class*="working-hours"]'
      ],
      description: [
        '[class*="description"]',
        '[class*="about"]',
        '[class*="details-text"]'
      ],
      coordinates: [
        '[data-coordinates]',
        '[class*="coordinates"]'
      ]
    };
    
    // Extract each field using selectors
    for (const [field, fieldSelectors] of Object.entries(selectors)) {
      for (const selector of fieldSelectors) {
        const el = document.querySelector(selector);
        if (el) {
          data[field] = el.textContent?.trim() || el.getAttribute('href') || el.getAttribute('data-coordinates');
          break;
        }
      }
    }
    
    // Enhanced extraction using text content analysis
    const pageText = document.body.innerText || '';
    
    // Extract rating from text patterns
    if (!data.rating) {
      const ratingPatterns = [
        /(\d+[,.]\d+)\s*из\s*5/,
        /Оценка\s*(\d+[,.]\d+)/i,
        /(\d\.\d)\s*\n*\s*Оценка/i
      ];
      for (const pattern of ratingPatterns) {
        const match = pageText.match(pattern);
        if (match) {
          data.rating = match[1].replace(',', '.');
          break;
        }
      }
    }
    
    // Extract review count
    if (!data.reviewCount) {
      const reviewMatch = pageText.match(/(\d+)\s+(оценок|отзывов?)/);
      if (reviewMatch) data.reviewCount = reviewMatch[1];
    }
    
    // Extract phone from text
    if (!data.phone) {
      const phoneMatch = pageText.match(/(\+7\s*\(?\d{3}\)?\s*\d{3}[-\s]?\d{2}[-\s]?\d{2})/);
      if (phoneMatch) data.phone = phoneMatch[1];
    }
    
    // Extract hours from text patterns
    if (!data.hours) {
      const hoursMatch = pageText.match(/(круглосуточно|24 часа|пн-вс|ежедневно)/i);
      if (hoursMatch) data.hours = hoursMatch[1];
    }
    
    // Extract social links
    const socialSelectors = [
      'a[href*="instagram.com"]',
      'a[href*="facebook.com"]',
      'a[href*="vk.com"]',
      'a[href*="telegram.me"]',
      'a[href*="whatsapp.com"]',
      'a[href*="youtube.com"]'
    ];
    
    socialSelectors.forEach(selector => {
      const el = document.querySelector(selector);
      if (el && el.href) {
        data.socialLinks.push({
          platform: selector.match(/(\w+)\.com/)?.[1] || 'social',
          url: el.href
        });
      }
    });
    
    // Extract features/amenities
    const featureSelectors = [
      '[class*="feature"]',
      '[class*="amenity"]',
      '[class*="service"]'
    ];
    
    featureSelectors.forEach(selector => {
      const elements = document.querySelectorAll(selector);
      elements.forEach(el => {
        const text = el.textContent?.trim();
        if (text && text.length < 100) {
          data.features.push(text);
        }
      });
    });
    
    // Extract photos
    const photoSelectors = [
      '[class*="gallery"] img',
      '[class*="photo"] img',
      '[class*="image"] img',
      '[class*="card-media"] img'
    ];
    
    for (const selector of photoSelectors) {
      const photos = document.querySelectorAll(selector);
      if (photos.length > 0) {
        data.photos = Array.from(photos).slice(0, 20).map(img => ({
          src: img.src,
          alt: img.alt,
          width: img.naturalWidth,
          height: img.naturalHeight
        })).filter(p => p.src && !p.src.startsWith('data:'));
        break;
      }
    }
    
    // Extract reviews with more details
    const reviewSelectors = [
      '[class*="review-card"]',
      '[class*="review-item"]',
      '[class*="review"]'
    ];
    
    for (const selector of reviewSelectors) {
      const reviewElements = document.querySelectorAll(selector);
      if (reviewElements.length > 0) {
        data.reviews = Array.from(reviewElements).slice(0, 10).map(el => {
          const textEl = el.querySelector('[class*="text"], [class*="content"]') || el;
          const authorEl = el.querySelector('[class*="author"], [class*="user"]');
          const ratingEl = el.querySelector('[class*="rating"], [class*="stars"]');
          const dateEl = el.querySelector('[class*="date"], [class*="time"]');
          
          return {
            text: textEl.textContent?.trim().substring(0, 500),
            author: authorEl?.textContent?.trim(),
            rating: ratingEl?.textContent?.trim(),
            date: dateEl?.textContent?.trim()
          };
        }).filter(r => r.text);
        break;
      }
    }
    
    // Extract prices if available
    const priceSelectors = [
      '[class*="price"]',
      '[class*="cost"]'
    ];
    
    priceSelectors.forEach(selector => {
      const elements = document.querySelectorAll(selector);
      elements.forEach(el => {
        const text = el.textContent?.trim();
        if (text && text.match(/\d/)) {
          data.prices.push(text);
        }
      });
    });
    
    // Extract from URL
    const urlMatch = window.location.pathname.match(/\/org\/(\d+)/);
    if (urlMatch) {
      data.yandexOrgId = urlMatch[1];
    }
    
    return data;
  }
  
  // ==========================================
  // GOOGLE MAPS EXTRACTION
  // ==========================================
  
  function extractGoogleData() {
    const data = {
      name: null,
      address: null,
      category: null,
      rating: null,
      reviewCount: null,
      phone: null,
      website: null,
      hours: null,
      coordinates: null,
      photos: [],
      reviews: []
    };
    
    // Google Maps uses dynamic content, try to extract from various sources
    const selectors = {
      name: [
        'h1[class*="title"]',
        '[data-testid="title"]',
        'h1'
      ],
      address: [
        '[data-item-id="address"]',
        '[class*="address"]',
        '[data-tooltip="Адрес"]'
      ],
      rating: [
        '[class*="rating"]',
        '[role="img"][aria-label*="звезд"]'
      ],
      phone: [
        '[data-item-id="phone"]',
        'a[href^="tel:"]'
      ],
      website: [
        '[data-item-id="website"]',
        'a[data-tooltip="Сайт"]'
      ]
    };
    
    for (const [field, fieldSelectors] of Object.entries(selectors)) {
      for (const selector of fieldSelectors) {
        const el = document.querySelector(selector);
        if (el) {
          data[field] = el.textContent?.trim() || el.getAttribute('href');
          break;
        }
      }
    }
    
    // Extract place ID from URL
    const placeMatch = window.location.href.match(/!1s([^!]+)/);
    if (placeMatch) {
      data.googlePlaceId = placeMatch[1];
    }
    
    return data;
  }
  
  function extractGenericData() {
    return {
      headings: Array.from(document.querySelectorAll('h1, h2, h3')).map(h => ({
        level: h.tagName,
        text: h.textContent?.trim()
      })),
      paragraphs: Array.from(document.querySelectorAll('p')).slice(0, 10).map(p => 
        p.textContent?.trim()
      ).filter(Boolean)
    };
  }
  
  // ==========================================
  // STRUCTURED DATA EXTRACTION
  // ==========================================
  
  function extractStructuredData() {
    const data = [];
    
    // JSON-LD
    const jsonLdScripts = document.querySelectorAll('script[type="application/ld+json"]');
    jsonLdScripts.forEach(script => {
      try {
        data.push({
          type: 'JSON-LD',
          content: JSON.parse(script.textContent)
        });
      } catch (e) {
        // Invalid JSON
      }
    });
    
    // Microdata
    const microdataElements = document.querySelectorAll('[itemscope]');
    if (microdataElements.length > 0) {
      data.push({
        type: 'Microdata',
        count: microdataElements.length,
        types: Array.from(new Set(Array.from(microdataElements).map(el => el.getAttribute('itemtype'))))
      });
    }
    
    return data;
  }
  
  // ==========================================
  // OPEN GRAPH EXTRACTION
  // ==========================================
  
  function extractOpenGraph() {
    const og = {};
    const metaTags = document.querySelectorAll('meta[property^="og:"]');
    
    metaTags.forEach(tag => {
      const property = tag.getAttribute('property');
      if (property) {
        og[property.replace('og:', '')] = tag.content;
      }
    });
    
    return og;
  }
  
  // ==========================================
  // RETURN COLLECTED DATA
  // ==========================================
  
  // Calculate data size
  const dataSize = JSON.stringify(collectedData).length;
  collectedData.dataSize = {
    bytes: dataSize,
    kilobytes: (dataSize / 1024).toFixed(2)
  };
  
  // Log to console for debugging
  console.log('🔍 GeoAI Pro - Data collected:', collectedData);
  
  // Return data for further processing
  window.__geoaiCollectedData = collectedData;
  
  return collectedData;
})();
