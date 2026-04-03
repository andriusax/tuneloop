class AddRecommendationsToTrackAnalyses < ActiveRecord::Migration[8.1]
  def change
    add_column :track_analyses, :recommendations, :text
  end
end
