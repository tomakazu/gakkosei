require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Gakkosei
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 7.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w(assets tasks))

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # Browser origins allowed to call the API with cookies. Used by CORS
    # (config/initializers/cors.rb) and by the CSRF check in ApplicationController.
    # Comma-separated. If unset outside development/test, no origin is allowed.
    default_origin = Rails.env.local? ? "http://localhost:8080" : ""
    config.x.frontend_origins = ENV.fetch("FRONTEND_ORIGIN", default_origin)
                                   .split(",").map { |origin| origin.strip.chomp("/") }.reject(&:empty?)
    if config.x.frontend_origins.include?("*")
      raise ArgumentError, "FRONTEND_ORIGIN must list exact origins; '*' does not work with cookies"
    end
  end
end
