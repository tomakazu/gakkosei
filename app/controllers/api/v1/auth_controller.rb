module Api
  module V1
    class AuthController < BaseController
      skip_before_action :authenticate_request, only: [:login, :signup, :logout]
      # Optional, so that an expired cookie can still be cleared.
      before_action :authenticate_optional, only: [:logout]

      def login
        user = User.find_by(email: params[:email])
        if user&.authenticate(params[:password])
          token = issue_token(user)
          # `profile` is the old name for `profile_id`, kept for existing clients.
          render json: { token: token, user: user_json(user).merge(profile: user.profile&.id) }, status: :ok
        else
          render json: { error: "Invalid email or password" }, status: :unauthorized
        end
      end

      # The username belongs to the profile, which is created afterwards
      # with POST /api/v1/profiles, so it is null here.
      def signup
        user = User.new(user_params)

        if user.save
          token = issue_token(user)
          render json: { token: token, user: user_json(user) }, status: :created
        else
          render json: { errors: user.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def logout
        cookies.delete(AUTH_COOKIE, **auth_cookie_scope)
        head :no_content
      end

      def me
        render json: { user: user_json(current_user) }
      end

      private

      def user_params
        params.permit(:email, :password)
      end

      def user_json(user)
        { id: user.id, username: user.profile&.username, profile_id: user.profile&.id }
      end

      # Creates a token and also stores it in the auth cookie, with the same expiry.
      def issue_token(user)
        expires_at = JsonWebToken::LIFETIME.from_now
        token = JsonWebToken.encode({ user_id: user.id }, expires_at)

        cookies[AUTH_COOKIE] = {
          value: token,
          expires: expires_at,
          httponly: true,
          same_site: :lax,
          secure: Rails.env.production?,
          **auth_cookie_scope
        }
        token
      end

      # A cookie is only deleted if path and domain match the ones it was set with.
      def auth_cookie_scope
        { path: "/", domain: ENV["COOKIE_DOMAIN"].presence }.compact
      end
    end
  end
end
