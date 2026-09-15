Rails.application.routes.draw do
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  root "pages#home"

  namespace :api do
    resources :registrations, only: [ :create ] do
      post :verify, on: :member
    end
  end
  post "/webhooks/razorpay", to: "webhooks#razorpay"

  namespace :admin do
    root to: "dashboard#index"
    resource :session, only: [ :new, :create, :destroy ]
  end
end
