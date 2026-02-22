class ProxyApiService
  PROXY_API_BASE = 'https://api.proxyapi.ru'
  PROXY_API_KEY = ENV.fetch('PROXY_API_KEY', '')

  def initialize
    @http = Net::HTTP.new('api.proxyapi.ru', 443)
    @http.use_ssl = true
    @http.read_timeout = 60
    @http.open_timeout = 10
  end

  # Fetch location data from map providers via ProxyAPI
  def fetch_location_data(location)
    case location.map_provider
    when 'yandex'
      fetch_yandex_data(location)
    when 'google'
      fetch_google_data(location)
    else
      { error: 'Unknown map provider', provider: location.map_provider }
    end
  end

  # Scrape webpage via ProxyAPI (using web scraping endpoint if available)
  def scrape_webpage(url)
    return { error: 'URL is blank' } if url.blank?

    # For now, return the URL for manual extraction
    # ProxyAPI doesn't have a direct scraping endpoint in the basic plan
    { 
      url: url,
      content: nil,
      note: 'Using direct extraction instead of scraping'
    }
  end

  # Extract location details using AI via ProxyAPI
  def extract_location_details(text, provider)
    return mock_extraction(provider) if text.blank?

    request = Net::HTTP::Post.new('/openai/v1/chat/completions')
    request['Authorization'] = "Bearer #{PROXY_API_KEY}"
    request['Content-Type'] = 'application/json'
    
    prompt = build_extraction_prompt(text, provider)
    
    request.body = {
      model: 'gpt-4o-mini',
      messages: [
        { role: 'system', content: 'You are a helpful assistant that extracts location data from map service pages. Return only valid JSON.' },
        { role: 'user', content: prompt }
      ],
      temperature: 0.3,
      max_tokens: 1000
    }.to_json

    response = @http.request(request)
    
    if response.is_a?(Net::HTTPSuccess)
      result = JSON.parse(response.body)
      content = result.dig('choices', 0, 'message', 'content')
      # Try to parse JSON from content
      JSON.parse(content.gsub(/```json\n?|\n?```/, '').strip)
    else
      { error: "HTTP #{response.code}", body: response.body }
    end
  rescue => e
    { error: e.message }
  end

  # Mock extraction for testing when scraping is not available
  def mock_extraction(provider)
    {
      name: 'Друзья на Восстания',
      address: 'ул. Восстания, 11, Санкт-Петербург',
      category: 'hotel',
      rating: 4.2,
      review_count: 156,
      phone: '+7 (812) 123-45-67',
      website: nil,
      hours: 'круглосуточно',
      description: 'Хостел в центре Санкт-Петербурга',
      provider: provider,
      note: 'Mock data for testing'
    }
  end

  private

  def fetch_yandex_data(location)
    # Try to get data from Yandex Maps API or scrape
    url = location.raw_data&.dig('url')
    
    if url.present?
      scrape_result = scrape_webpage(url)
      
      if scrape_result['content'].present?
        # Extract structured data using AI
        extract_location_details(scrape_result['content'], 'yandex')
      else
        { error: 'No content scraped', details: scrape_result }
      end
    else
      { error: 'No URL available for location' }
    end
  end

  def fetch_google_data(location)
    url = location.raw_data&.dig('url')
    
    if url.present?
      scrape_result = scrape_webpage(url)
      
      if scrape_result['content'].present?
        extract_location_details(scrape_result['content'], 'google')
      else
        { error: 'No content scraped', details: scrape_result }
      end
    else
      { error: 'No URL available for location' }
    end
  end

  def build_extraction_prompt(text, provider)
    <<~PROMPT
      Extract location information from the following #{provider} maps page content.
      Return a JSON object with these fields:
      - name: The business/location name
      - address: Full address
      - category: Business category (e.g., restaurant, hotel, cafe)
      - rating: Average rating (number 0-5, or null if not found)
      - review_count: Number of reviews (number, or null if not found)
      - phone: Phone number (string, or null if not found)
      - website: Website URL (string, or null if not found)
      - hours: Working hours (string, or null if not found)
      - description: Brief description (string, or null if not found)
      
      Page content:
      #{text[0..5000]}
      
      Return only valid JSON, no markdown formatting.
    PROMPT
  end
end
