# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Keeps the MCP token out of the plugin settings in clear text (Redmine stores
  # plugin settings as plain strings). The value is encrypted and signed with a
  # key derived from Rails' secret_key_base, so a tampered or foreign value is
  # refused instead of being trusted; a token stored before encryption existed is
  # still read as it is, so an upgrade does not invalidate it.
  module Secret

    PURPOSE = 'agile_mcp_token'.freeze

    def self.encrypt(value)
      text = value.to_s
      return '' if text.empty?

      encryptor.encrypt_and_sign(text)
    end

    def self.decrypt(value)
      text = value.to_s
      return '' if text.empty?

      encryptor.decrypt_and_verify(text)
    rescue ActiveSupport::MessageEncryptor::InvalidMessage, ArgumentError
      text
    end

    # True when the stored value is one this installation wrote.
    def self.encrypted?(value)
      text = value.to_s
      return false if text.empty?

      encryptor.decrypt_and_verify(text)
      true
    rescue ActiveSupport::MessageEncryptor::InvalidMessage, ArgumentError
      false
    end

    def self.encryptor
      @encryptor ||= begin
        key = ActiveSupport::KeyGenerator.new(Rails.application.secret_key_base)
                                        .generate_key(PURPOSE, 32)
        ActiveSupport::MessageEncryptor.new(key)
      end
    end

  end
end
