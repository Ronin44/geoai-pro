class User < ApplicationRecord
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  has_many :locations, dependent: :destroy
  has_many :audit_reports, dependent: :destroy
  has_many :reviews, dependent: :destroy

  before_create :generate_api_key

  validates :api_key, uniqueness: true, allow_nil: true

  private

  def generate_api_key
    self.api_key = SecureRandom.hex(32)
  end
end
