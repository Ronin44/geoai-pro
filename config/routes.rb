Rails.application.routes.draw do
  devise_for :users
  
  # API routes for bookmarklet
  namespace :api do
    namespace :v1 do
      resources :probes, only: [:create]
      resources :locations, only: [:index, :show, :create]
    end
  end
  
  # Dashboard
  root "dashboard#index"
  get "dashboard", to: "dashboard#index"
  
  # Resources
  resources :locations do
    resources :audit_reports, only: [:index, :show, :create]
    resources :reviews, only: [:index, :create]
  end
  
  resources :audit_reports, only: [:index, :show, :destroy] do
    member do
      get :pdf
    end
  end
  
  # Health check
  get "up" => "rails/health#show", as: :rails_health_check
end
