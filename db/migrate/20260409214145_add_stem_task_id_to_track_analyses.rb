class AddStemTaskIdToTrackAnalyses < ActiveRecord::Migration[8.1]
  def change
    add_column :track_analyses, :stem_task_id, :string
  end
end
