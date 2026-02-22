(function() {
  'use strict';

  const PROBE_CONFIG = {
    apiUrl: 'http://localhost:3002/api/v1/probes',
    apiKey: null // Will be set by user
  };

  // Styles for the probe overlay
  const STYLES = `
    #geoai-probe-overlay {
      position: fixed;
      top: 0;
      left: 0;
      width: 100%;
      height: 100%;
      background: rgba(0, 0, 0, 0.8);
      z-index: 999999;
      display: flex;
      align-items: center;
      justify-content: center;
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
    }
    #geoai-probe-modal {
      background: #1e293b;
      border-radius: 12px;
      padding: 24px;
      max-width: 500px;
      width: 90%;
      color: #f1f5f9;
      box-shadow: 0 25px 50px -12px rgba(0, 0, 0, 0.5);
    }
    #geoai-probe-modal h2 {
      margin: 0 0 16px 0;
      font-size: 20px;
      color: #38bdf8;
    }
    #geoai-probe-modal p {
      margin: 0 0 20px 0;
      color: #94a3b8;
      line-height: 1.5;
    }
    #geoai-probe-modal .location-info {
      background: #334155;
      padding: 12px;
      border-radius: 8px;
      margin-bottom: 20px;
    }
    #geoai-probe-modal .location-info strong {
      color: #f1f5f9;
    }
    #geoai-probe-buttons {
      display: flex;
      gap: 12px;
    }
    #geoai-probe-modal button {
      flex: 1;
      padding: 12px 20px;
      border: none;
      border-radius: 6px;
      font-size: 14px;
      font-weight: 600;
      cursor: pointer;
      transition: all 0.2s;
    }
    #geoai-probe-scan {
      background: #0ea5e9;
      color: white;
    }
    #geoai-probe-scan:hover {
      background: #0284c7;
    }
    #geoai-probe-cancel {
      background: #475569;
      color: #f1f5f9;
    }
    #geoai-probe-cancel:hover {
      background: #64748b;
    }
    #geoai-probe-status {
      margin-top: 16px;
      padding: 12px;
      border-radius: 6px;
      font-size: 14px;
      display: none;
    }
    #geoai-probe-status.success {
      background: #065f46;
      color: #6ee7b7;
      display: block;
    }
    #geoai-probe-status.error {
      background: #7f1d1d;
      color: #fca5a5;
      display: block;
    }
    #geoai-probe-status.loading {
      background: #1e3a8a;
      color: #93c5fd;
      display: block;
    }
  `;

  // Data extractors for different map providers
  const DataExtractors = {
    yandex: {
      detect: () => window.location.hostname.includes('yandex'),
      extract: () => {
        const title = document.querySelector('h1[class*="title"], .card-title-view__title, [data-testid="title"]')?.textContent?.trim();
        const rating = document.querySelector('.rating__value, [class*="rating"][class*="value"]')?.textContent?.trim();
        const address = document.querySelector('.address, [class*="address"], [data-testid="address"]')?.textContent?.trim();
        const category = document.querySelector('.category, [class*="category"], [data-testid="category"]')?.textContent?.trim();
        
        // Extract reviews
        const reviewElements = document.querySelectorAll('.review, [class*="review"], [data-testid="review"]');
        const reviews = Array.from(reviewElements).slice(0, 10).map(el => ({
          text: el.querySelector('.text, [class*="text"]')?.textContent?.trim(),
          rating: el.querySelector('.rating, [class*="rating"]')?.textContent?.trim(),
          author: el.querySelector('.author, [class*="author"]')?.textContent?.trim()
        })).filter(r => r.text);

        // Extract photos
        const photoElements = document.querySelectorAll('img[src*="maps.yandex"], img[src*="avatars.mds.yandex"]');
        const photos = Array.from(photoElements).slice(0, 20).map(img => img.src);

        return {
          name: title,
          rating: parseFloat(rating) || 0,
          address: address,
          category: category,
          reviews: reviews,
          photos: photos,
          map_provider: 'yandex',
          external_id: window.location.pathname.split('/').pop()
        };
      }
    },
    google: {
      detect: () => window.location.hostname.includes('google'),
      extract: () => {
        const title = document.querySelector('h1[data-test-id="title"], h1[class*="fontHeadlineLarge"], [jsan*="name"]')?.textContent?.trim();
        const rating = document.querySelector('span[role="img"][aria-label*="звезд"], span[aria-label*="stars"]')?.getAttribute('aria-label')?.match(/[\d,]+/)?.[0]?.replace(',', '.');
        const address = document.querySelector('button[data-item-id*="address"], [data-testid="address"]')?.textContent?.trim();
        const category = document.querySelector('button[jsaction*="category"], [jsan*="category"]')?.textContent?.trim();

        // Extract reviews
        const reviewElements = document.querySelectorAll('.jftiEf, [data-testid="review"]');
        const reviews = Array.from(reviewElements).slice(0, 10).map(el => ({
          text: el.querySelector('.wiI7pd, [class*="review-text"]')?.textContent?.trim(),
          rating: el.querySelector('span[role="img"]')?.getAttribute('aria-label')?.match(/\d/)?.[0],
          author: el.querySelector('.d4r55, [class*="author"]')?.textContent?.trim()
        })).filter(r => r.text);

        // Extract photos
        const photoElements = document.querySelectorAll('img[src*="googleusercontent"], img[src*="maps.gstatic"]');
        const photos = Array.from(photoElements).slice(0, 20).map(img => img.src);

        return {
          name: title,
          rating: parseFloat(rating) || 0,
          address: address,
          category: category,
          reviews: reviews,
          photos: photos,
          map_provider: 'google',
          external_id: new URLSearchParams(window.location.search).get('place_id') || window.location.pathname
        };
      }
    }
  };

  // Detect map provider and extract data
  function detectAndExtract() {
    for (const [provider, extractor] of Object.entries(DataExtractors)) {
      if (extractor.detect()) {
        const data = extractor.extract();
        return { provider, data };
      }
    }
    return null;
  }

  // Create and show overlay
  function showOverlay(locationData) {
    // Remove existing overlay
    const existing = document.getElementById('geoai-probe-overlay');
    if (existing) existing.remove();

    // Add styles
    const styleEl = document.createElement('style');
    styleEl.textContent = STYLES;
    document.head.appendChild(styleEl);

    // Create overlay
    const overlay = document.createElement('div');
    overlay.id = 'geoai-probe-overlay';
    overlay.innerHTML = `
      <div id="geoai-probe-modal">
        <h2>🔍 Обнаружена карточка</h2>
        <div class="location-info">
          <strong>${locationData.name || 'Неизвестное место'}</strong><br>
          ${locationData.address || 'Адрес не найден'}<br>
          ${locationData.rating ? `⭐ ${locationData.rating}` : ''}
          ${locationData.category ? `• ${locationData.category}` : ''}
        </div>
        <p>Начать сканирование для ИИ-аудита? Данные будут отправлены на сервер для анализа.</p>
        <div id="geoai-probe-buttons">
          <button id="geoai-probe-scan">🚀 Сканировать</button>
          <button id="geoai-probe-cancel">Отмена</button>
        </div>
        <div id="geoai-probe-status"></div>
      </div>
    `;

    document.body.appendChild(overlay);

    // Event listeners
    document.getElementById('geoai-probe-cancel').addEventListener('click', () => {
      overlay.remove();
    });

    document.getElementById('geoai-probe-scan').addEventListener('click', () => {
      sendData(locationData);
    });

    // Close on overlay click
    overlay.addEventListener('click', (e) => {
      if (e.target === overlay) overlay.remove();
    });
  }

  // Send data to server
  async function sendData(locationData) {
    const statusEl = document.getElementById('geoai-probe-status');
    const scanBtn = document.getElementById('geoai-probe-scan');
    
    // Get API key from user
    const apiKey = prompt('Введите ваш API ключ:');
    if (!apiKey) return;

    statusEl.className = 'loading';
    statusEl.textContent = '⏳ Отправка данных...';
    scanBtn.disabled = true;

    try {
      const response = await fetch(PROBE_CONFIG.apiUrl, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'X-API-Key': apiKey
        },
        body: JSON.stringify({
          probe: {
            name: locationData.name,
            address: locationData.address,
            category: locationData.category,
            rating: locationData.rating,
            map_provider: locationData.map_provider,
            external_id: locationData.external_id,
            raw_data: locationData,
            reviews: locationData.reviews
          }
        })
      });

      const result = await response.json();

      if (response.ok) {
        statusEl.className = 'success';
        statusEl.innerHTML = `✅ ${result.message}<br>Location ID: ${result.location_id}`;
        setTimeout(() => {
          document.getElementById('geoai-probe-overlay').remove();
        }, 3000);
      } else {
        throw new Error(result.error || 'Unknown error');
      }
    } catch (error) {
      statusEl.className = 'error';
      statusEl.textContent = `❌ Ошибка: ${error.message}`;
      scanBtn.disabled = false;
    }
  }

  // Main execution
  function init() {
    const result = detectAndExtract();
    
    if (!result) {
      alert('GeoAI Probe: Карточка не обнаружена. Откройте страницу места на Яндекс или Google Картах.');
      return;
    }

    if (!result.data.name) {
      alert('GeoAI Probe: Не удалось извлечь данные. Убедитесь, что карточка полностью загружена.');
      return;
    }

    showOverlay(result.data);
  }

  // Run
  init();
})();
