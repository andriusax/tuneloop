class User < ApplicationRecord
  has_many :track_analyses, dependent: :destroy
  def self.from_omniauth(auth)
    user = find_or_initialize_by(spotify_id: auth.uid)
    user.email         = auth.info.email
    user.display_name  = auth.info.name
    user.image_url     = auth.info.image
    user.access_token  = auth.credentials.token
    user.refresh_token = auth.credentials.refresh_token if auth.credentials.refresh_token.present?
    user.token_expires_at = Time.at(auth.credentials.expires_at) if auth.credentials.expires_at.present?

    raw = auth.extra.raw_info
    user.followers_count = raw.dig("followers", "total") || 0
    user.country         = raw["country"]
    user.product         = raw["product"]

    user.save!
    user
  end

  def token_expired?
    token_expires_at.present? && token_expires_at <= Time.current
  end
end
