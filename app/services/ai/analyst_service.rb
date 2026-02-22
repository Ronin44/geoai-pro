module Ai
  class AnalystService
    # Score weights
    REVIEWS_WEIGHT = 0.30
    DESCRIPTION_WEIGHT = 0.30
    VISUALS_WEIGHT = 0.40

    # Benchmark thresholds
    BENCHMARKS = {
      reviews: {
        excellent: { min_rating: 4.5, min_count: 50, response_rate: 0.8 },
        good: { min_rating: 4.0, min_count: 20, response_rate: 0.5 },
        minimum: { min_rating: 3.0, min_count: 5, response_rate: 0.2 }
      },
      description: {
        excellent: { min_length: 500, has_keywords: true, has_contacts: true },
        good: { min_length: 300, has_keywords: true },
        minimum: { min_length: 100 }
      },
      visuals: {
        excellent: { photo_count: 10, has_logo: true, photo_quality: 'high' },
        good: { photo_count: 5, has_logo: true },
        minimum: { photo_count: 1 }
      }
    }.freeze

    def initialize
      @search_service = Ai::SearchService.new
      @embeddings_service = Ai::EmbeddingsService.new
      @proxy_api = ProxyApiService.new
      @client = OpenAI::Client.new(
        access_token: ENV.fetch("OPENAI_API_KEY", ENV.fetch("PROXY_API_KEY", nil)),
        uri_base: ENV.fetch("PROXY_API_URL", "https://api.openai.com")
      )
    end

    # Main analysis method
    def analyze_location(location)
      raw_data = location.raw_data || {}
      
      # Try to fetch additional data from ProxyAPI
      external_data = @proxy_api.fetch_location_data(location)
      
      # Merge external data with raw_data
      if external_data.is_a?(Hash) && !external_data['error']
        raw_data = raw_data.merge(external_data.stringify_keys)
        # Update location with better data if available
        location.update(
          name: external_data['name'] || location.name,
          address: external_data['address'] || location.address,
          category: external_data['category'] || location.category,
          average_rating: external_data['rating'] || location.average_rating
        )
      end
      
      # Calculate individual scores
      reviews_score = calculate_reviews_score(location, raw_data)
      description_score = calculate_description_score(raw_data)
      visuals_score = calculate_visuals_score(raw_data)

      # Calculate overall score
      overall_score = (
        reviews_score * REVIEWS_WEIGHT +
        description_score * DESCRIPTION_WEIGHT +
        visuals_score * VISUALS_WEIGHT
      ).round(2)

      # Generate recommendations based on expert knowledge
      recommendations = generate_recommendations(location, raw_data, {
        reviews: reviews_score,
        description: description_score,
        visuals: visuals_score
      })

      # Generate analysis summary using AI
      analysis_summary = generate_analysis_summary(location, overall_score, recommendations)

      {
        overall_score: overall_score,
        score_breakdown: {
          reviews_score: reviews_score,
          description_score: description_score,
          visuals_score: visuals_score,
          total: overall_score
        },
        recommendations: recommendations,
        analysis_summary: analysis_summary,
        comparison_with_benchmark: generate_benchmark_comparison(reviews_score, description_score, visuals_score)
      }
    end

    # Calculate Geo-Health Score for a location
    def calculate_health_score(location)
      result = analyze_location(location)
      result[:overall_score]
    end

    private

    def calculate_reviews_score(location, raw_data)
      reviews = location.reviews
      return 0 if reviews.blank?

      avg_rating = location.average_rating.to_f
      reviews_count = reviews.count
      
      # Calculate response rate
      answered_count = reviews.where.not(ai_response: nil).count
      response_rate = reviews_count > 0 ? answered_count.to_f / reviews_count : 0

      # Rating score (0-15 points)
      rating_score = case avg_rating
                     when 4.5..5.0 then 15
                     when 4.0...4.5 then 12
                     when 3.5...4.0 then 8
                     when 3.0...3.5 then 5
                     else 2
                     end

      # Reviews count score (0-10 points)
      count_score = case reviews_count
                    when 100.. then 10
                    when 50...100 then 8
                    when 20...50 then 6
                    when 10...20 then 4
                    when 5...10 then 2
                    else 1
                    end

      # Response rate score (0-5 points)
      response_score = (response_rate * 5).round

      [rating_score + count_score + response_score, 30].min
    end

    def calculate_description_score(raw_data)
      description = raw_data['description'].to_s
      return 0 if description.blank?

      length = description.length

      # Length score (0-15 points)
      length_score = case length
                     when 1000.. then 15
                     when 500...1000 then 12
                     when 300...500 then 8
                     when 100...300 then 4
                     else 2
                     end

      # Keywords score (0-10 points)
      keywords = %w[часы работы телефон адрес сайт email услуги цены]
      found_keywords = keywords.count { |kw| description.downcase.include?(kw) }
      keyword_score = (found_keywords.to_f / keywords.length * 10).round

      # Contact info score (0-5 points)
      has_phone = description.match?(/\+7\s?\(\?\d{3}\)?[\s.-]?\d{3}[\s.-]?\d{2}[\s.-]?\d{2}/)
      has_address = raw_data['address'].present?
      contact_score = (has_phone ? 3 : 0) + (has_address ? 2 : 0)

      [length_score + keyword_score + contact_score, 30].min
    end

    def calculate_visuals_score(raw_data)
      photos = raw_data['photos'] || []
      photo_count = photos.length

      # Photo count score (0-20 points)
      count_score = case photo_count
                    when 20.. then 20
                    when 10...20 then 16
                    when 5...10 then 12
                    when 3...5 then 6
                    when 1...3 then 3
                    else 0
                    end

      # Photo quality indicators (0-15 points)
      quality_score = 0
      quality_score += 5 if raw_data['has_logo'].present?
      quality_score += 5 if raw_data['has_interior_photos'].present?
      quality_score += 5 if raw_data['has_exterior_photos'].present?

      # Variety score (0-5 points)
      variety_score = [photo_count / 4, 5].min

      [count_score + quality_score + variety_score, 40].min
    end

    def generate_recommendations(location, raw_data, scores)
      critical = []
      seo_optimization = []
      visual_strategy = []

      # Critical issues
      if scores[:reviews] < 15
        critical << "Низкий рейтинг отзывов. Необходимо работать с негативными отзывами."
      end
      
      if location.reviews_count < 5
        critical << "Мало отзывов. Запустите программу сбора отзывов."
      end

      if raw_data['description'].to_s.length < 100
        critical << "Отсутствует описание компании. Добавьте подробное описание услуг."
      end

      # SEO Optimization
      if raw_data['description'].to_s.length < 300
        seo_optimization << "Увеличьте описание до 300+ символов для лучшей индексации."
      end

      # Search for relevant expert tips
      relevant_tips = @search_service.search_expert_tips("#{location.category} #{location.name}")
      relevant_tips.each do |tip|
        case tip[:category]
        when 'expert_tips'
          seo_optimization << tip[:content] if scores[:description] < 20
        when 'geo_rules'
          critical << tip[:content] if scores[:reviews] < 15
        end
      end

      # Visual Strategy
      photos = raw_data['photos'] || []
      if photos.length < 5
        visual_strategy << "Добавьте минимум 5 фотографий. Рекомендуется: интерьер, экстерьер, команда."
      end

      if !raw_data['has_logo']
        visual_strategy << "Загрузите логотип компании для узнаваемости бренда."
      end

      {
        critical: critical.uniq,
        seo_optimization: seo_optimization.uniq,
        visual_strategy: visual_strategy.uniq
      }
    end

    def generate_analysis_summary(location, overall_score, recommendations)
      total_recommendations = recommendations.values.flatten.length
      
      summary = "Анализ карточки '#{location.name}' показал общий балл #{overall_score}/100. "
      
      case overall_score
      when 80..100
        summary += "Карточка находится в отличном состоянии. "
      when 60..79
        summary += "Карточка в хорошем состоянии, но есть области для улучшения. "
      when 40..59
        summary += "Карточка требует внимания. Рекомендуется выполнить #{total_recommendations} улучшений. "
      else
        summary += "Карточка в критическом состоянии. Требуется срочная оптимизация. "
      end

      if recommendations[:critical].any?
        summary += "Приоритетные задачи: #{recommendations[:critical].first(2).join('; ')}."
      end

      summary
    end

    def generate_benchmark_comparison(reviews_score, description_score, visuals_score)
      {
        reviews: {
          current: reviews_score,
          target: 25,
          gap: [25 - reviews_score, 0].max
        },
        description: {
          current: description_score,
          target: 25,
          gap: [25 - description_score, 0].max
        },
        visuals: {
          current: visuals_score,
          target: 35,
          gap: [35 - visuals_score, 0].max
        }
      }
    end
  end
end
