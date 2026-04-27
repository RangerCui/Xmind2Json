# frozen_string_literal: true

module XmindToJson
  class Error < StandardError; end
  class FileNotFoundError < Error; end
  class InvalidFormatError < Error; end
  class EncryptedFileError < InvalidFormatError; end
  class ParseError < Error; end
end
