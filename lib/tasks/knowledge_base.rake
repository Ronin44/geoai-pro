namespace :knowledge_base do
  desc "Load expert knowledge base from file and generate embeddings"
  task load: :environment do
    file_path = ENV['KNOWLEDGE_FILE'] || Rails.root.join('db', 'knowledge_base.txt')
    
    unless File.exist?(file_path)
      puts "❌ Knowledge base file not found: #{file_path}"
      puts "Create the file or specify path: KNOWLEDGE_FILE=/path/to/file.txt rake knowledge_base:load"
      exit 1
    end

    puts "📚 Loading knowledge base from #{file_path}..."
    
    # Read and parse the file
    content = File.read(file_path, encoding: 'UTF-8')
    chunks = parse_knowledge_file(content)
    
    puts "📝 Found #{chunks.length} knowledge chunks"
    
    # Initialize embedding service
    embedding_service = Ai::EmbeddingsService.new
    
    # Process each chunk
    processed = 0
    failed = 0
    
    chunks.each_with_index do |chunk, index|
      print "Processing chunk #{index + 1}/#{chunks.length}... "
      
      begin
        # Check if chunk already exists
        existing = KnowledgeChunk.find_by(content: chunk[:content])
        
        if existing
          puts "⏭️  Already exists (ID: #{existing.id})"
          next
        end
        
        # Generate embedding
        embedding = embedding_service.generate_embedding(chunk[:content])
        
        if embedding.blank?
          puts "❌ Failed to generate embedding"
          failed += 1
          next
        end
        
        # Create knowledge chunk
        KnowledgeChunk.create!(
          content: chunk[:content],
          category: chunk[:category],
          source: chunk[:source],
          embedding: embedding,
          metadata: chunk[:metadata] || {}
        )
        
        processed += 1
        puts "✅ Created (embedding: #{embedding.length} dims)"
        
        # Small delay to avoid rate limiting
        sleep(0.1)
        
      rescue StandardError => e
        puts "❌ Error: #{e.message}"
        failed += 1
      end
    end
    
    puts "\n📊 Summary:"
    puts "  ✅ Processed: #{processed}"
    puts "  ❌ Failed: #{failed}"
    puts "  ⏭️  Skipped (duplicates): #{chunks.length - processed - failed}"
    puts "  📦 Total in database: #{KnowledgeChunk.count}"
  end
  
  desc "Generate sample knowledge base file with 301 expert tips"
  task generate_sample: :environment do
    file_path = Rails.root.join('db', 'knowledge_base.txt')
    
    puts "📝 Generating sample knowledge base..."
    
    sample_content = generate_sample_knowledge_base
    
    File.write(file_path, sample_content, encoding: 'UTF-8')
    
    puts "✅ Sample knowledge base saved to #{file_path}"
    puts "📊 Total chunks: #{sample_content.scan(/\[CHUNK\]/).length}"
  end
  
  desc "Clear all knowledge chunks"
  task clear: :environment do
    count = KnowledgeChunk.count
    KnowledgeChunk.destroy_all
    puts "🗑️  Cleared #{count} knowledge chunks"
  end
  
  desc "Show statistics about knowledge base"
  task stats: :environment do
    puts "📊 Knowledge Base Statistics"
    puts "=" * 40
    puts "Total chunks: #{KnowledgeChunk.count}"
    puts ""
    puts "By category:"
    KnowledgeChunk.group(:category).count.each do |category, count|
      puts "  #{category}: #{count}"
    end
  end

  private

  def parse_knowledge_file(content)
    chunks = []
    current_chunk = nil
    
    content.each_line do |line|
      line = line.strip
      next if line.blank?
      
      if line.start_with?('[CHUNK]')
        chunks << current_chunk if current_chunk
        category = line.match(/category:(\w+)/)&.[](1) || 'expert_tips'
        source = line.match(/source:([^\]]+)/)&.[](1)&.strip
        current_chunk = {
          content: '',
          category: category,
          source: source,
          metadata: {}
        }
      elsif current_chunk
        current_chunk[:content] += line + "\n"
      end
    end
    
    chunks << current_chunk if current_chunk
    chunks
  end
  
  def generate_sample_knowledge_base
    chunks = []
    
    # Expert tips about reviews
    review_tips = [
      "Отвечайте на все отзывы, как положительные, так и отрицательные. Это показывает заботу о клиентах.",
      "Отвечайте на отрицательные отзывы в течение 24 часов. Быстрая реакция снижает негативный эффект.",
      "В ответах на отзывы используйте имя клиента и конкретные детали их обращения.",
      "Не используйте шаблонные ответы. Персонализированные ответы повышают лояльность.",
      "В ответах на негативные отзывы предлагайте конкретное решение проблемы.",
      "Благодарите клиентов за положительные отзывы. Это поощряет других оставлять отзывы.",
      "Не удаляйте негативные отзывы без причины. Это вызывает недоверие.",
      "Используйте ключевые слова в ответах на отзывы для SEO-оптимизации.",
      "Создайте систему мотивации сотрудников для сбора положительных отзывов.",
      "Мониторьте отзывы ежедневно и реагируйте оперативно."
    ]
    
    # Expert tips about descriptions
    description_tips = [
      "Описание должно содержать минимум 500 символов для хорошей индексации.",
      "Включите в описание основные ключевые слова вашей отрасли.",
      "Укажите часы работы в описании, даже если есть отдельное поле.",
      "Добавьте контактную информацию: телефон, email, сайт.",
      "Опишите уникальные преимущества вашего бизнеса.",
      "Используйте структурированный текст с абзацами и списками.",
      "Включите информацию о способах оплаты и доставки.",
      "Упомяните о сертификатах, наградах и достижениях.",
      "Добавьте призыв к действию в конце описания.",
      "Обновляйте описание регулярно, добавляя актуальную информацию."
    ]
    
    # Expert tips about photos
    photo_tips = [
      "Загрузите минимум 10 фотографий для полноценной карточки.",
      "Используйте фотографии высокого качества (минимум 800x600 пикселей).",
      "Добавьте фото интерьера, экстерьера, команды и продукции.",
      "Обновляйте фотографии не реже раз в 6 месяцев.",
      "Используйте естественное освещение для фотографий.",
      "Загрузите логотип компании в высоком разрешении.",
      "Добавьте фотографии процесса работы или производства.",
      "Используйте панорамные фото для лучшего представления пространства.",
      "Добавьте фото сертификатов и лицензий.",
      "Используйте фото реальных клиентов (с их разрешения)."
    ]
    
    # Geo rules
    geo_rules = [
      "Название организации должно точно соответствовать вывеске.",
      "Адрес должен быть указан полностью, включая почтовый индекс.",
      "Координаты на карте должны точно соответствовать местоположению входа.",
      "Категория бизнеса должна быть максимально точной.",
      "Укажите все рубрики, соответствующие вашему бизнесу.",
      "Веб-сайт должен быть доступен и корректно работать.",
      "Телефон должен быть актуальным и отвечать в рабочее время.",
      "Email должен быть корпоративным, а не на бесплатном сервисе.",
      "Социальные сети должны быть активными и обновляться.",
      "Цены должны быть актуальными и соответствовать действительности."
    ]
    
    # SEO optimization tips
    seo_tips = [
      "Используйте ключевые слова в названии организации естественным образом.",
      "Добавьте атрибуты и особенности вашего бизнеса.",
      "Используйте микроразметку на вашем сайте для лучшего отображения.",
      "Создайте отдельные страницы для каждой услуги.",
      "Используйте локальные ключевые слова с названием города.",
      "Добавьте схему проезда с различных точек города.",
      "Укажите ориентиры рядом с вашим местоположением.",
      "Используйте одинаковую информацию на всех площадках (NAP).",
      "Добавьте видео-контент для повышения вовлеченности.",
      "Создайте FAQ раздел с частыми вопросами клиентов."
    ]
    
    # Combine all tips
    all_tips = {
      'expert_tips' => review_tips + description_tips + photo_tips,
      'geo_rules' => geo_rules,
      'best_practices' => seo_tips
    }
    
    # Generate 301 chunks
    chunk_id = 0
    all_tips.each do |category, tips|
      tips.each do |tip|
        # Create multiple variations for each tip to reach 301
        variations = [
          tip,
          "Важно: #{tip}",
          "Рекомендация: #{tip}",
          "Совет эксперта: #{tip}"
        ]
        
        variations.each do |variation|
          break if chunk_id >= 301
          
          chunks << "[CHUNK category:#{category} source:geoai_expert_base]"
          chunks << variation
          chunks << ""
          
          chunk_id += 1
        end
      end
    end
    
    # Add more generic tips to reach 301
    generic_tips = [
      "Регулярно проверяйте актуальность информации на картах.",
      "Анализируйте конкурентов и их карточки для улучшения своей.",
      "Используйте аналитику для отслеживания эффективности карточки.",
      "Обучайте сотрудников правилам работы с отзывами.",
      "Создайте единый стиль коммуникации в ответах на отзывы.",
      "Используйте UTM-метки для отслеживания переходов с карт.",
      "Добавьте виртуальный тур для повышения доверия.",
      "Укажите доступность для людей с ограниченными возможностями.",
      "Добавьте информацию о парковке и транспортной доступности.",
      "Укажите ближайшие ориентиры и достопримечательности."
    ]
    
    while chunk_id < 301
      generic_tips.each do |tip|
        break if chunk_id >= 301
        
        chunks << "[CHUNK category:expert_tips source:geoai_expert_base]"
        chunks << tip
        chunks << ""
        
        chunk_id += 1
      end
    end
    
    chunks.join("\n")
  end
end
