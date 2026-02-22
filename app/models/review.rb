class Review < ApplicationRecord
  belongs_to :user
  belongs_to :location

  validates :text, presence: true
  validates :rating, presence: true, numericality: { 
    greater_than_or_equal_to: 1, 
    less_than_or_equal_to: 5 
  }
  validates :sentiment, inclusion: { in: %w[positive neutral negative unknown] }, allow_nil: true

  enum :sentiment, {
    positive: 'positive',
    neutral: 'neutral',
    negative: 'negative',
    unknown: 'unknown'
  }

  scope :recent, -> { order(created_at: :desc) }
  scope :by_sentiment, ->(sentiment) { where(sentiment: sentiment) }
  scope :positive, -> { where(sentiment: 'positive') }
  scope :negative, -> { where(sentiment: 'negative') }
  scope :unanswered, -> { where(ai_response: nil) }
  scope :appealed, -> { where.not(appeal_status: nil) }

  def answered?
    ai_response.present?
  end

  def appealed?
    appeal_status.present?
  end

  def analyze_sentiment!
    return if text.blank?

    # Simple sentiment analysis based on keywords
    positive_words = %w[отлично прекрасно замечательно люблю рекомендую хорошо классно супер спасибо]
    negative_words = %w[плохо ужасно ненавижу никогда долго медленно грубость проблема ошибка]

    text_lower = text.downcase
    positive_count = positive_words.count { |w| text_lower.include?(w) }
    negative_count = negative_words.count { |w| text_lower.include?(w) }

    self.sentiment = if positive_count > negative_count
                       'positive'
                     elsif negative_count > positive_count
                       'negative'
                     else
                       'neutral'
                     end

    save!
  end
end
