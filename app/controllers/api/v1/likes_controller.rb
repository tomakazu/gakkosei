module Api
  module V1
    class LikesController < BaseController
      before_action :set_likeable

      # POST /api/v1/videos/:video_id/like
      # POST /api/v1/comments/:comment_id/like
      def create
        current_profile.likes.find_or_create_by!(likeable: @likeable)
        render json: like_state
      rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
        # Two requests at the same moment: the other one already liked it. Still a success.
        render json: like_state
      end

      # DELETE /api/v1/videos/:video_id/like
      # DELETE /api/v1/comments/:comment_id/like
      def destroy
        current_profile.likes.find_by(likeable: @likeable)&.destroy
        render json: like_state
      end

      private

      # The route tells us what is being liked: /videos/:video_id/like or /comments/:comment_id/like.
      def set_likeable
        @likeable = if params[:comment_id]
                      Comment.find(params[:comment_id])
                    else
                      Video.find(params[:video_id])
                    end

        # A comment on a private video is as hidden as the video itself.
        video = @likeable.is_a?(Comment) ? @likeable.video : @likeable
        render_not_found unless visible?(video)
      rescue ActiveRecord::RecordNotFound
        render_not_found
      end

      def visible?(video)
        !video.private_video? || video.profile_id == current_profile&.id
      end

      def render_not_found
        render json: { error: "#{likeable_name} not found" }, status: :not_found
      end

      def likeable_name
        params[:comment_id] ? "Comment" : "Video"
      end

      def like_state
        {
          liked: current_profile.likes.exists?(likeable: @likeable),
          likes_count: @likeable.reload.likes_count
        }
      end
    end
  end
end
