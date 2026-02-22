module Ai
  class EmbeddingsService
    EMBEDDING_MODEL = "text-embedding-3-small".freeze
    EMBEDDING_DIMENSIONS = 1536
    CACHE_TTL = 7.days

    def initialize
      @client = OpenAI::Client.new(
        access_token: ENV.fetch("OPENAI_API_KEY", ENV.fetch("PROXY_API_KEY", nil)),
        uri_base: ENV.fetch("PROXY_API_URL", "https://api.openai.com")
      )
      @redis = $redis
    end

    # Generate embedding for text with Redis caching
    def generate_embedding(text)
      return nil if text.blank?

      cache_key = generate_cache_key(text)
      
      # Try to get from cache
      cached_embedding = get_cached_embedding(cache_key)
      return cached_embedding if cached_embedding.present?

      # Generate new embedding
      embedding = fetch_embedding_from_api(text)
      
      # Cache the result
      cache_embedding(cache_key, embedding) if embedding.present?
      
      embedding
    end

    # Generate embeddings for multiple texts (batch processing)
    def generate_embeddings_batch(texts)
      return [] if texts.blank?

      results = []
      texts.each do |text|
        results << generate_embedding(text)
      end
      results
    end

    # Calculate cosine similarity between two embeddings
    def cosine_similarity(embedding1, embedding2)
      return 0 if embedding1.blank? || embedding2.blank?
      return 0 if embedding1.length != embedding2.length

      dot_product = embedding1.zip(embedding2).map { |a, b| a * b }.sum
      magnitude1 = Math.sqrt(embedding1.map { |x| x**2 }.sum)
      magnitude2 = Math.sqrt(embedding2.map { |x| x**2 }.sum)

      return 0 if magnitude1.zero? || magnitude2.zero?

      dot_product / (magnitude1 * magnitude2)
    end

    private

    def generate_cache_key(text)
      "embedding:#{Digest::SHA256.hexdigest(text)}"
    end

    def get_cached_embedding(cache_key)
      cached = @redis.get(cache_key)
      return nil if cached.blank?

      JSON.parse(cached)
    rescue JSON::ParserError
      nil
    end

    def cache_embedding(cache_key, embedding)
      @redis.setex(cache_key, CACHE_TTL.to_i, embedding.to_json)
    end

    def fetch_embedding_from_api(text)
      response = @client.embeddings(
        parameters: {
          model: EMBEDDING_MODEL,
          input: text.truncate(8000) # OpenAI limit
        }
      )

      return nil if response["data"].blank?

      response["data"].first["embedding"]
    rescue StandardError => e
      Rails.logger.error("Embedding generation failed: #{e.message}")
      nil
    end
  end
end
