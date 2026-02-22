class ApplicationController < ActionController::Base
  protect_from_forgery with: :exception, unless: -> { request.format.json? || Rails.env.development? }
  
  before_action :authenticate_user!, unless: :api_request?
  before_action :configure_permitted_parameters, if: :devise_controller?

  private

  def api_request?
    request.path.start_with?('/api/')
  end

  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_up, keys: [:email, :password, :password_confirmation])
    devise_parameter_sanitizer.permit(:account_update, keys: [:email, :password, :password_confirmation])
  end
end
