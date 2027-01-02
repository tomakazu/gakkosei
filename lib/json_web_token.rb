class JsonWebToken
  SECRET_KEY = Rails.application.credentials.secret_key_base
  LIFETIME = 24.hours

  def self.encode(payload, exp = LIFETIME.from_now)
    payload[:exp] = exp.to_i
    JWT.encode(payload, SECRET_KEY)
  end

  def self.decode(token)
    decoded = JWT.decode(token, SECRET_KEY)[0]
    HashWithIndifferentAccess.new(decoded)
  rescue JWT::ExpiredSignature, JWT::DecodeError
    nil
  end
end