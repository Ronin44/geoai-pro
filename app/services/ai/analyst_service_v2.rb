module Ai
  class AnalystServiceV2
    # New format: Score, Summary, Positives, Negatives, Action Plan
    
    DEFAULT_TIMEOUT = 60 # seconds
    MAX_RETRIES = 2
    
    def initialize
      @search_service = Ai::SearchService.new
      @embeddings_service = Ai::EmbeddingsService.new
      
      # Configure client with timeout and proper error handling
      # For ProxyAPI: https://api.proxyapi.ru/openai/v1
      @client = OpenAI::Client.new(
        access_token: ENV.fetch("PROXY_API_KEY", ENV.fetch("OPENAI_API_KEY", nil)),
        uri_base: proxy_api_base_url,
        request_timeout: DEFAULT_TIMEOUT,
        log_errors: Rails.env.development?
      )
    end
    
    def proxy_api_base_url
      # ProxyAPI uses OpenAI-compatible endpoint
      proxy_url = ENV.fetch("PROXY_API_URL", nil)
      return nil if proxy_url.blank? || proxy_url == "https://api.openai.com"
      
      # Ensure URL ends with /v1 for OpenAI compatibility
      proxy_url.end_with?("/v1") ? proxy_url : "#{proxy_url}/v1"
    end

    # Main analysis with new format
    def analyze_location(location)
      # Collect all available data
      data = collect_location_data(location)
      
      # Calculate score (0-100)
      score = calculate_comprehensive_score(data)
      
      # Generate AI-powered analysis
      ai_analysis = generate_ai_analysis(location, data, score)
      
      {
        overall_score: score,
        summary: ai_analysis[:summary],
        positives: ai_analysis[:positives],
        negatives: ai_analysis[:negatives],
        action_plan: ai_analysis[:action_plan],
        score_breakdown: data[:scores],
        raw_analysis: ai_analysis[:raw]
      }
    end

    private

    def collect_location_data(location)
      raw = location.raw_data || {}
      extracted = raw['extracted'] || {}
      
      {
        name: location.name,
        category: location.category,
        address: location.address,
        rating: location.average_rating,
        review_count: location.reviews.count,
        reviews_text: location.reviews.limit(10).pluck(:text).join("\n"),
        full_text: location.full_text || raw['full_text'] || '',
        description: location.description,
        metadata: raw['metadata'] || {},
        extracted: extracted,
        photos_count: location.photos_count,
        has_description: location.description.present? || (raw['full_text'] || '').length > 200,
        has_phone: location.phone.present? || extracted['phone'].present?,
        has_website: location.website.present? || extracted['website'].present?,
        has_hours: location.hours.present? || extracted['hours'].present?,
        has_email: location.email.present?,
        social_links: location.social_links_list,
        features: location.features_list,
        prices: location.prices_list,
        map_provider: location.map_provider
      }
    end

    def calculate_comprehensive_score(data)
      scores = {}
      
      # 1. Profile Completeness (0-25 points)
      scores[:completeness] = calculate_completeness_score(data)
      
      # 2. Reviews Quality (0-25 points)
      scores[:reviews] = calculate_reviews_score(data)
      
      # 3. Content Quality (0-25 points)
      scores[:content] = calculate_content_score(data)
      
      # 4. Visual Content (0-25 points)
      scores[:visuals] = calculate_visuals_score(data)
      
      total = scores.values.sum
      data[:scores] = scores.merge(total: total)
      
      total
    end

    def calculate_completeness_score(data)
      score = 0
      score += 5 if data[:name].present? && data[:name].length > 3
      score += 5 if data[:address].present? && data[:address].length > 10
      score += 5 if data[:has_phone]
      score += 5 if data[:has_website]
      score += 5 if data[:has_hours]
      score
    end

    def calculate_reviews_score(data)
      return 0 if data[:review_count] == 0
      
      score = 0
      # Rating component (0-10)
      rating = data[:rating].to_f
      score += case rating
               when 4.5..5.0 then 10
               when 4.0...4.5 then 8
               when 3.5...4.0 then 6
               when 3.0...3.5 then 4
               else 2
               end
      
      # Count component (0-10)
      count = data[:review_count]
      score += case count
               when 100.. then 10
               when 50...100 then 8
               when 20...50 then 6
               when 10...20 then 4
               when 5...10 then 2
               else 1
               end
      
      # Recency bonus (0-5)
      score += 5 if count > 0
      
      score
    end

    def calculate_content_score(data)
      score = 0
      text = data[:full_text] || ''
      
      # Description length (0-15)
      score += case text.length
               when 2000.. then 15
               when 1000...2000 then 12
               when 500...1000 then 8
               when 200...500 then 4
               else 2
               end
      
      # Keywords presence (0-10)
      keywords = %w[цена стоимость услуга контакт телефон адрес часы работы]
      found = keywords.count { |kw| text.downcase.include?(kw) }
      score += (found.to_f / keywords.length * 10).round
      
      score
    end

    def calculate_visuals_score(data)
      score = 0
      count = data[:photos_count]
      
      # Photo count (0-20)
      score += case count
               when 20.. then 20
               when 10...20 then 16
               when 5...10 then 12
               when 3...5 then 6
               when 1...3 then 3
               else 0
               end
      
      # Variety bonus (0-5)
      score += 5 if count >= 5
      
      score
    end

    def generate_ai_analysis(location, data, score)
      prompt = build_analysis_prompt(location, data, score)
      
      retries = 0
      begin
        Rails.logger.info("[AnalystServiceV2] Calling AI API for location #{location.id}...")
        
        response = @client.chat(
          parameters: {
            model: "gpt-4o-mini",
            messages: [
              { role: "system", content: system_prompt },
              { role: "user", content: prompt }
            ],
            temperature: 0.7,
            max_tokens: 2000
          }
        )
        
        if response.nil? || response["choices"].nil? || response["choices"].empty?
          Rails.logger.error("[AnalystServiceV2] Empty response from AI API")
          return generate_fallback_analysis(data, score)
        end
        
        content = response.dig("choices", 0, "message", "content")
        Rails.logger.info("[AnalystServiceV2] AI response received, length: #{content&.length || 0}")
        
        parse_ai_response(content)
        
      rescue Net::ReadTimeout, Net::OpenTimeout => e
        retries += 1
        if retries <= MAX_RETRIES
          Rails.logger.warn("[AnalystServiceV2] Timeout, retrying (#{retries}/#{MAX_RETRIES})...")
          sleep(2 ** retries) # Exponential backoff
          retry
        else
          Rails.logger.error("[AnalystServiceV2] Max retries reached: #{e.message}")
          generate_fallback_analysis(data, score)
        end
      rescue => e
        Rails.logger.error("[AnalystServiceV2] AI API error: #{e.class} - #{e.message}")
        generate_fallback_analysis(data, score)
      end
    end

    def system_prompt
      <<~PROMPT
        Ты — профессиональный аналитик локальных бизнесов. 
        Проанализируй карточку компании и предоставь структурированный ответ:
        
        1. ОЦЕНКА: число от 0 до 100
        2. ВЫЖИМКА: краткое резюме (2-3 предложения)
        3. ПЛЮСЫ: 3-5 сильных сторон (списком)
        4. МИНУСЫ: 3-5 проблем и недочётов (списком)
        5. ПЛАН: пошаговые рекомендации (3-5 пунктов с приоритетами)
        
        Отвечай на русском языке, профессионально и конкретно.
      PROMPT
    end

    def build_analysis_prompt(location, data, score)
      social_info = data[:social_links]&.map { |s| "#{s['platform']}: #{s['url']}" }&.join(', ') || 'Нет'
      features_info = data[:features]&.join(', ') || 'Не указаны'
      prices_info = data[:prices]&.join(', ') || 'Не указаны'
      
      <<~PROMPT
        Название: #{location.name}
        Категория: #{location.category || 'Не указана'}
        Адрес: #{location.address}
        Рейтинг: #{data[:rating]}/5
        Количество отзывов: #{data[:review_count]}
        Количество фото: #{data[:photos_count]}
        
        Контактная информация:
        - Телефон: #{location.phone || (data[:has_phone] ? 'Указан' : 'Не указан')}
        - Сайт: #{location.website || (data[:has_website] ? 'Указан' : 'Не указан')}
        - Email: #{location.email || 'Не указан'}
        - Социальные сети: #{social_info}
        
        Данные профиля:
        - Часы работы: #{location.hours || (data[:has_hours] ? 'Указаны' : 'Не указаны')}
        - Описание: #{data[:has_description] ? 'Есть' : 'Отсутствует'}
        - Особенности: #{features_info}
        - Цены: #{prices_info}
        
        Описание:
        #{location.description || data[:full_text]&.first(500) || 'Нет описания'}
        
        Примеры отзывов:
        #{data[:reviews_text]&.first(500) || 'Нет отзывов'}
        
        Рассчитанная оценка: #{score}/100
        
        Проанализируй эту карточку и предоставь:
        1. Оценку (подтверди или скорректируй)
        2. Краткую выжимку
        3. Плюсы (что хорошо)
        4. Минусы (что плохо)
        5. Пошаговый план улучшений
      PROMPT
    end

    def parse_ai_response(content)
      return generate_fallback_analysis({}, 0) if content.blank?
      
      Rails.logger.info("[AnalystServiceV2] Parsing AI response (#{content.length} chars)")
      
      # More flexible parsing
      result = {
        summary: "",
        positives: [],
        negatives: [],
        action_plan: [],
        raw: content
      }
      
      # Try to extract sections with regex
      # Summary: after "Выжимка" or "Резюме" until next section
      if content =~ /(?:выжимка|резюме|сводка)[:\s]*
?(.*?)(?:

|
(?:плюсы|минусы|план)|$)/mi
        result[:summary] = $1.strip.gsub(/\n/, ' ')
      end
      
      # Extract list items from sections
      result[:positives] = extract_list_items(content, /(?:плюсы|достоинства|сильные стороны)[:\s]*
?(.*?)(?:

|
(?:минусы|недостатки|план)|$)/mi)
      result[:negatives] = extract_list_items(content, /(?:минусы|недостатки|слабые стороны|проблемы)[:\s]*
?(.*?)(?:

|
(?:план|рекомендации|выводы)|$)/mi)
      result[:action_plan] = extract_list_items(content, /(?:план|рекомендации|что делать|действия)[:\s]*\n?(.*?)(?:\n\n|$)/mi)
      
      # Fallback parsing if regex didn't work
      if result[:summary].blank?
        result[:summary] = extract_first_paragraph(content)
      end
      
      # Ensure we have at least some items
      result[:positives] = ["Карточка присутствует в поиске"] if result[:positives].empty?
      result[:negatives] = ["Требуется дополнительная информация"] if result[:negatives].empty?
      result[:action_plan] = ["Заполнить все поля профиля"] if result[:action_plan].empty?
      
      Rails.logger.info("[AnalystServiceV2] Parsed: summary=#{result[:summary].length} chars, positives=#{result[:positives].count}, negatives=#{result[:negatives].count}, plan=#{result[:action_plan].count}")
      
      result
    end
    
    def extract_list_items(content, section_regex)
      return [] unless content =~ section_regex
      
      section = $1.strip
      
      # Split by newlines and clean up
      items = section.split("\n").map(&:strip).reject do |line|
        line.empty? || 
        line.length < 3 ||
        line.match?(/^(плюсы|минусы|план|рекомендации)[:\s]*$/i)
      end
      
      # Clean up bullet markers
      items.map { |item| item.gsub(/^[\s•\-\*\d.)]+\s*/, '').strip }.reject(&:empty?)
    end
    
    def extract_first_paragraph(content)
      # Extract first meaningful paragraph (not headers)
      lines = content.split("\n").map(&:strip).reject(&:empty?)
      lines.reject { |l| l.match?(/^(оценка|выжимка|плюсы|минусы|план|резюме|итог)[:\s]/i) }.first || ""
    end

    def generate_fallback_analysis(data, score)
      {
        summary: generate_fallback_summary(data, score),
        positives: generate_fallback_positives(data),
        negatives: generate_fallback_negatives(data),
        action_plan: generate_fallback_plan(data),
        raw: "Fallback analysis"
      }
    end

    def generate_fallback_summary(data, score)
      case score
      when 80..100
        "Отличная карточка с полным набором данных. Высокий рейтинг и активность."
      when 60..79
        "Хорошая карточка, но есть области для улучшения. Рекомендуется добавить контент."
      when 40..59
        "Средняя карточка. Требуется работа над описанием и визуальным контентом."
      else
        "Карточка требует существенной доработки. Многие важные поля не заполнены."
      end
    end

    def generate_fallback_positives(data)
      positives = []
      positives << "Карточка присутствует в #{data[:map_provider]}" if data[:map_provider].present?
      positives << "Указан адрес" if data[:address].present?
      positives << "Есть контактный телефон" if data[:has_phone]
      positives << "Есть отзывы (#{data[:review_count]})" if data[:review_count] > 0
      positives << "Есть фотографии (#{data[:photos_count]})" if data[:photos_count] > 0
      positives << "Рейтинг #{data[:rating]}/5" if data[:rating].to_f >= 4.0
      positives.empty? ? ["Карточка создана"] : positives
    end

    def generate_fallback_negatives(data)
      negatives = []
      negatives << "Отсутствует описание" unless data[:has_description]
      negatives << "Нет контактного телефона" unless data[:has_phone]
      negatives << "Нет сайта" unless data[:has_website]
      negatives << "Нет часов работы" unless data[:has_hours]
      negatives << "Мало отзывов (#{data[:review_count]})" if data[:review_count] < 10
      negatives << "Мало фото (#{data[:photos_count]})" if data[:photos_count] < 5
      negatives << "Низкий рейтинг (#{data[:rating]})" if data[:rating].to_f < 3.5
      negatives.empty? ? ["Требуется детальный анализ"] : negatives
    end

    def generate_fallback_plan(data)
      plan = []
      plan << "1. Добавить подробное описание компании (300+ символов)"
      plan << "2. Указать контактный телефон" unless data[:has_phone]
      plan << "3. Добавить сайт компании" unless data[:has_website]
      plan << "4. Указать часы работы" unless data[:has_hours]
      plan << "5. Загрузить минимум 5 фотографий" if data[:photos_count] < 5
      plan << "6. Активизировать сбор отзывов" if data[:review_count] < 20
      plan << "7. Отвечать на все отзывы"
      plan
    end
  end
end
