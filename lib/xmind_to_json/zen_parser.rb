# frozen_string_literal: true

require 'json'
require 'xmind_to_json/errors'

module XmindToJson
  # Parser for XMind Zen / 2020+ format (content.json).
  class ZenParser
    class << self
      def parse(content_json)
        parsed = JSON.parse(content_json)
        parsed = parsed['sheets'] if parsed.is_a?(Hash) && parsed['sheets'].is_a?(Array)

        unless parsed.is_a?(Array)
          raise ParseError, "content.json top-level must be an Array, got #{parsed.class}"
        end

        parsed.map { |sheet| normalize_sheet(sheet) }
      rescue JSON::ParserError => e
        raise ParseError, "JSON parse failed: #{e.message}"
      end

      private

      def normalize_sheet(sheet)
        unless sheet.is_a?(Hash)
          raise ParseError, "content.json sheet entries must be Hashes, got #{sheet.class}"
        end

        result = sheet.dup
        root = sheet['rootTopic'] || sheet['topic']

        result.delete('topic')
        result['rootTopic'] = normalize_topic(root) if root
        result['relationships'] = normalize_relationships(sheet['relationships']) if sheet.key?('relationships')

        result
      end

      def normalize_topic(topic)
        raise ParseError, "topic entries must be Hashes, got #{topic.class}" unless topic.is_a?(Hash)

        result = topic.dup
        result['children'] = normalize_children(topic['children']) if topic.key?('children')
        result['notes'] = normalize_notes(topic['notes']) if topic.key?('notes')
        result['labels'] = normalize_labels(topic['labels']) if topic.key?('labels')
        result['markers'] = normalize_markers(topic['markers']) if topic.key?('markers')
        result['boundaries'] = normalize_hash_array(topic['boundaries']) if topic.key?('boundaries')
        result['summaries'] = normalize_hash_array(topic['summaries']) if topic.key?('summaries')
        result
      end

      def normalize_children(children)
        return { 'attached' => normalize_topic_array(children) } if children.is_a?(Array)
        return {} if children.nil?

        unless children.is_a?(Hash)
          raise ParseError, "topic children must be an Array or Hash, got #{children.class}"
        end

        children.each_with_object({}) do |(type, topics), memo|
          list = normalize_topic_array(topics)
          memo[type] = list unless list.empty?
        end
      end

      def normalize_topic_array(topics)
        Array(topics).each_with_object([]) do |topic, memo|
          raise ParseError, "topic entries must be Hashes, got #{topic.class}" unless topic.is_a?(Hash)

          memo << normalize_topic(topic)
        end
      end

      def normalize_notes(notes)
        return { 'plain' => { 'content' => notes } } if notes.is_a?(String)
        return notes if notes.is_a?(Hash)

        raise ParseError, "topic notes must be a String or Hash, got #{notes.class}"
      end

      def normalize_labels(labels)
        Array(labels).each_with_object([]) do |label, memo|
          if label.is_a?(Hash)
            value = label['title'] || label['text'] || label['name']
            memo << value if value
          elsif !label.nil?
            memo << label
          end
        end
      end

      def normalize_markers(markers)
        Array(markers).each_with_object([]) do |marker, memo|
          normalized = if marker.is_a?(Hash)
                         marker_id = marker['markerId'] || marker['id']
                         next if marker_id.nil? || marker_id.to_s.empty?

                         marker.merge('markerId' => marker_id)
                       else
                         marker_id = marker.to_s
                         next if marker_id.empty?

                         { 'markerId' => marker_id }
                       end

          memo << normalized
        end
      end

      def normalize_hash_array(items)
        Array(items).each_with_object([]) do |item, memo|
          memo << item if item.is_a?(Hash)
        end
      end

      def normalize_relationships(relationships)
        Array(relationships).each_with_object([]) do |relationship, memo|
          next unless relationship.is_a?(Hash)

          normalized = relationship.dup
          normalized['end1Id'] ||= normalized.delete('end1') || normalized['fromTopicId']
          normalized['end2Id'] ||= normalized.delete('end2') || normalized['toTopicId']
          memo << normalized
        end
      end
    end
  end
end
