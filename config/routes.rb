Rails.application.routes.draw do
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  root "pages#home"

  get "/work-with-us", to: "staff_applications#new", as: :work_with_us
  post "/work-with-us", to: "staff_applications#create"
  get "/work-with-us/thanks", to: "staff_applications#thanks", as: :work_with_us_thanks

  namespace :api do
    resources :registrations, only: [ :create ] do
      post :verify, on: :member
      post :check_phone, on: :collection
    end
  end
  post "/webhooks/razorpay", to: "webhooks#razorpay"

  namespace :admin do
    root to: "dashboard#index"
    resource :session, only: [ :new, :create, :destroy ]
    resource :batch, only: [ :edit, :update ]

    resources :registrations do
      collection do
        get :roster
        get :export
      end
      member do
        get :print
      end
    end

    resources :staff_applications, only: [ :index, :show, :update ] do
      collection do
        get :export
      end
      member do
        get :print
      end
    end
  end
end
