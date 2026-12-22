module Api
  module V1
    class ProfilesController < BaseController
      def create
        # Check first: building a second has_one profile would destroy the existing one.
        if current_user.profile
          return render json: { error: "Profile already exists" }, status: :conflict
        end

        profile = Profile.new(profile_params.merge(user: current_user))

        if profile.save
          render json: profile_response(profile), status: :created
        else
          render json: { errors: profile.errors.full_messages }, status: :unprocessable_content
        end
      end

      private

      # JSON bodies are wrapped under "profile" automatically, so the app can send top-level keys.
      def profile_params
        params.require(:profile).permit(
          :username, :first_name, :last_name, :display_name,
          :description, :dob, :country_code, :mobile_number
        )
      end

      def profile_response(profile)
        profile.slice(
          :id, :username, :first_name, :last_name, :display_name, :description,
          :dob, :country_code, :mobile_number, :visibility
        ).merge(name: profile.name)
      end
    end
  end
end
