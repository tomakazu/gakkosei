module Api
  module V1
    class CommentsController < BaseController

      skip_before_action :authenticate_request, only: [:index]
      before_action :authenticate_optional, only: [:index]

      def create
        comment = current_profile.comments.new(comment_params)
        if comment.save
          render json: { id: comment.id, body: comment.body, video_id: comment.video_id, parent_id: comment.parent_id }, status: :created
        else
          render json: { errors: comment.errors.full_messages }, status: :unprocessable_content
        end
      end

      def index
        comments = Comment.where(video_id: params[:video_id], parent_id: nil).order(created_at: :desc).to_a
        liked_ids = liked_comment_ids_for(comments)

        render json: comments.map { |c| comment_response(c, liked: liked_ids.include?(c.id)) }
      end

      def update
        comment = current_profile.comments.find(params[:id])
        if comment_params[:body].blank?
            return render json: { error: "Comment cannot be blank" }, status: :unprocessable_content
        end

        comment.update_columns(body: comment_params[:body], updated_at: Time.current)
        render json: comment_response(comment, liked: liked?(comment))
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Comment not found or not yours" }, status: :not_found
      end

      private

      def comment_params
        params.require(:comment).permit(:body, :video_id, :parent_id)
      end

      def liked_comment_ids_for(comments)
        return Set.new unless current_profile

        current_profile.likes.where(likeable: comments).pluck(:likeable_id).to_set
      end

      def liked?(comment)
        current_profile ? current_profile.likes.exists?(likeable: comment) : false
      end

      def comment_response(comment, liked: false)
        {
          id: comment.id,
          body: comment.body,
          liked_by_me: liked,
          parent_id: comment.parent_id,
          profile_id: comment.profile_id
        }
      end
    end
  end
end