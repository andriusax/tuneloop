class AddMurekaFieldsToTrackAnalyses < ActiveRecord::Migration[8.1]
  def change
    add_column :track_analyses, :mureka_song_url, :string
    add_column :track_analyses, :mureka_status, :string
  end
end
