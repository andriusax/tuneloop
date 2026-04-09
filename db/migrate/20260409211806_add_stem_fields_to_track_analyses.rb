class AddStemFieldsToTrackAnalyses < ActiveRecord::Migration[8.1]
  def change
    add_column :track_analyses, :vocal_stem_url, :string
    add_column :track_analyses, :instrumental_stem_url, :string
    add_column :track_analyses, :stem_status, :string
  end
end
