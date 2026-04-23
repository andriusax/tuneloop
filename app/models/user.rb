class User < ApplicationRecord
  has_many :track_analyses, dependent: :destroy

  def token_expired?
    token_expires_at.present? && token_expires_at <= Time.current
  end
end
