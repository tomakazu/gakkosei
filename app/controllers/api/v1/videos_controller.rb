module Api
  module V1
    class VideosController < BaseController

      skip_before_action :authenticate_request, only: [:index, :show]
      before_action :authenticate_optional, only: [:index, :show]

      def create
        video = current_user.profile.videos.new(video_params)
        if video.save
          render json: { id: video.id, status: video.status }, status: :created
        else
          render json: { errors: video.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def show
        video = Video.find(params[:id])
        render json: video_response(video, liked: liked?(video))
      end

      def index
        videos = Video.public_video.order(created_at: :desc).to_a
        liked_ids = liked_video_ids_for(videos)

        render json: videos.map { |v| video_response(v, liked: liked_ids.include?(v.id)) }
      end

      def update
        video = current_user.videos.find_by(id: params[:id])

        if video.update(video_params)
          render json: video_response(video, liked: liked?(video))
        else
            render json: { errors: video.errors.full_messages }, status: :unprocessable_content
        end
        
        rescue ActiveRecord::RecordNotFound
        render json: { error: "Video not found or not yours" }, status: :not_found
      end

      private

      def video_params
        params.require(:video).permit(:title, :description, :visibility, :raw_video)
      end

      private
      def liked_video_ids_for(videos)
        return Set.new unless current_user

        current_user.profile.likes.where(video_id: videos.map(&:id)).pluck(:video_id).to_set
      end

      def liked?(video)
        current_user ? current_user.likes.exists?(video: video) : false
      end

      def video_response(video, liked: false)
        {
          id: video.id,
          title: video.title,
          description: video.description,
          status: video.status,
          duration_seconds: video.duration_seconds,
          manifest_url: video.manifest_url,
          view_count: video.view_count,
          likes_count: video.likes_count,
          liked_by_me: liked
        }
      end
    end
  end
end