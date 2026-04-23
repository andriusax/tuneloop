Rails.application.routes.draw do
  root "sessions#new"

  get  "/auth/spotify",          to: "sessions#authorize"
  get  "/auth/spotify/callback", to: "sessions#create"
  get  "/auth/failure",          to: "sessions#failure"
  delete "/logout",              to: "sessions#destroy", as: :logout

  get "/dashboard",    to: "dashboard#show",      as: :dashboard
  get "/playlists",        to: "playlists#index", as: :playlists
  get "/playlists/:id",    to: "playlists#show",  as: :playlist
  get  "/tracks",         to: "tracks#index",   as: :tracks
  get  "/tracks/preview", to: "tracks#preview"
  post "/tracks/sync",    to: "tracks#sync",    as: :sync_tracks

  get  "/mood",       to: "moods#select", as: :mood_select
  get  "/mood/match", to: "moods#match",  as: :mood_match

  get  "/track_analyses/similar",    to: "track_analyses#similar",    as: :similar_track_analyses
  post "/track_analyses/save_track", to: "track_analyses#save_track", as: :save_track_track_analyses
  resources :track_analyses, only: [ :index, :create, :show ]

  get "up" => "rails/health#show", as: :rails_health_check
end
