Rails.application.routes.draw do
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  root "pages#home"
  get "/sitemap.xml", to: "sitemaps#show", defaults: { format: :xml }, as: :sitemap
  get "/course", to: "pages#course", as: :course

  get "/receipts/all/:token", to: "receipts#all", as: :all_receipts, constraints: { token: /[^\/]+/ }
  get "/receipts/:receipt", to: "receipts#show", as: :receipt, constraints: { receipt: /PFD-[A-Z0-9]+/ }

  get "/careers", to: "staff_applications#new", as: :careers
  post "/careers", to: "staff_applications#create"
  get "/careers/thanks", to: "staff_applications#thanks", as: :careers_thanks
  # Registration fee: a page to (re)try paying, and the button that opens Razorpay.
  get "/careers/pay/:receipt", to: "staff_applications#pay", as: :careers_pay, constraints: { receipt: /PFS-[A-Z0-9]+/ }
  post "/careers/pay/:receipt", to: "staff_applications#start_payment", constraints: { receipt: /PFS-[A-Z0-9]+/ }
  get "/work-with-us", to: "pages#work_with_us", as: :work_with_us
  get "/investors", to: "pages#investors", as: :investors

  namespace :api do
    resources :registrations, only: [ :create ]
    post "/receipts/lookup", to: "receipts#lookup"
    resources :balance_payments, only: [ :create ] do
      post :lookup, on: :collection
    end
  end
  get "/pay-balance", to: "pay_balance#show", as: :pay_balance
  get "/payment-callback/registration/:id", to: "payment_callbacks#registration", as: :registration_payment_callback
  get "/payment-callback/balance/:id", to: "payment_callbacks#balance", as: :balance_payment_callback
  get "/payment-callback/staff/:id", to: "payment_callbacks#staff_application", as: :staff_payment_callback
  get "/my-receipts", to: "my_receipts#show", as: :my_receipts
  post "/webhooks/razorpay", to: "webhooks#razorpay"

  namespace :admin do
    root to: "dashboard#index"
    resource :session, only: [ :new, :create, :destroy ]
    resources :batches, except: [ :destroy ] do
      member do
        post :activate
        post :deactivate
        get :export
      end
    end
    resources :class_slots, only: [ :index, :create, :update, :destroy ]

    get "/maintenance", to: "site_settings#edit_maintenance", as: :maintenance
    get "/staff-fee", to: "site_settings#edit_staff_fee", as: :staff_fee
    patch "/staff-fee", to: "site_settings#update_staff_fee"
    patch "/maintenance", to: "site_settings#update_maintenance"

    # Deliberately not linked from anywhere in the admin UI - reachable
    # only via this direct URL, to lock the site if hosting isn't paid.
    get "/site-lock", to: "site_settings#edit_hosting", as: :site_lock
    patch "/site-lock", to: "site_settings#update_hosting"

    resources :registrations do
      collection do
        get :roster
        get :export
      end
      member do
        get :print
        post :record_payment
        get :student_export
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
