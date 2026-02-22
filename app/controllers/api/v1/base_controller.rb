module Api
  module V1
    class BaseController < ApplicationController
      skip_before_action :verify_authenticity_token
      skip_before_action :authenticate_user!
      
      before_action :authenticate_api_key!

      private

      def authenticate_api_key!
        api_key = request.headers['X-API-Key'] || params[:api_key]
        
        if api_key.blank?
          render json: { error: 'API key is missing' }, status: :unauthorized
          return
        end

        @current_user = User.find_by(api_key: api_key)
        
        if @current_user.nil?
          render json: { error: 'Invalid API key' }, status: :unauthorized
          return
        end
      end

      def current_user
        @current_user
      end
    end
  end
end
