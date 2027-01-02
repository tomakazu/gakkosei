Rails.application.config.middleware.insert_before 0, Rack::Cors do
  allow do
    # Exact origins only: browsers refuse cookies with a wildcard origin.
    origins(*Rails.configuration.x.frontend_origins)

    resource "*",
      headers: :any,
      methods: [:get, :post, :put, :patch, :delete, :options, :head],
      credentials: true
  end
end
