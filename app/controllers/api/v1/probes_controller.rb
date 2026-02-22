module Api
  module V1
    class ProbesController < BaseController
      def create
        probe_data = probe_params
        
        # Extract data from raw_data if main fields are missing
        raw = probe_data[:raw_data] || {}
        
        # Create or update location
        location = Location.find_or_initialize_by(
          user: current_user,
          external_id: probe_data[:external_id] || raw[:external_id]
        )
        
        location.assign_attributes(
          name: probe_data[:name] || raw[:title] || raw[:extracted]&.dig(:name) || 'Unknown Location',
          address: probe_data[:address] || raw[:address] || raw[:extracted]&.dig(:address) || 'Address not provided',
          category: probe_data[:category] || raw[:category] || raw[:extracted]&.dig(:category) || 'General',
          average_rating: probe_data[:rating] || raw[:rating] || raw[:extracted]&.dig(:rating) || 0,
          map_provider: probe_data[:map_provider] || raw[:map_provider] || 'unknown',
          full_html: probe_data[:full_html],
          full_text: probe_data[:full_text],
          raw_data: probe_data[:raw_data],
          # New contact fields
          phone: probe_data[:phone] || raw[:extracted]&.dig(:phone),
          website: probe_data[:website] || raw[:extracted]&.dig(:website),
          email: probe_data[:email] || raw[:extracted]&.dig(:email),
          hours: probe_data[:hours] || raw[:extracted]&.dig(:hours),
          description: probe_data[:description] || raw[:extracted]&.dig(:description),
          social_links: (probe_data[:socialLinks] || raw[:extracted]&.dig(:socialLinks))&.to_json,
          features: (probe_data[:features] || raw[:extracted]&.dig(:features))&.to_json,
          prices: (probe_data[:prices] || raw[:extracted]&.dig(:prices))&.to_json
        )

        if location.save
          # Create reviews if provided
          create_reviews(location, probe_data[:reviews]) if probe_data[:reviews].present?
          
          # Trigger async audit
          Geo::AuditJob.perform_later(location)

          render json: {
            success: true,
            location_id: location.id,
            message: 'Location data received. Audit started.'
          }, status: :created
        else
          render json: {
            success: false,
            errors: location.errors.full_messages
          }, status: :unprocessable_entity
        end
      end

      private

      def probe_params
        params.require(:probe).permit(
          :name,
          :address,
          :category,
          :rating,
          :map_provider,
          :external_id,
          :url,
          :title,
          :full_html,
          :full_text,
          :phone,
          :website,
          :email,
          :hours,
          :description,
          metadata: {},
          extracted: {},
          images: [:src, :alt, :width, :height],
          structured_data: [],
          raw_data: {},
          reviews: [:text, :rating, :author, :date, :external_id],
          photos: [:src, :alt, :width, :height],
          socialLinks: [:platform, :url],
          features: [],
          prices: []
        )
      end

      def create_reviews(location, reviews_data)
        reviews_data.each do |review_data|
          Review.find_or_create_by(
            location: location,
            external_id: review_data[:external_id]
          ) do |review|
            review.user = current_user
            review.text = review_data[:text]
            review.rating = review_data[:rating]
            review.author_name = review_data[:author]
            review.reviewed_at = review_data[:date]
          end
        end
      end
    end
  end
end
