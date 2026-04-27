# frozen_string_literal: true

require 'rexml/document'
require 'strscan'
require 'xmind_to_json/errors'

module XmindToJson
  # Parser for XMind 8 and earlier formats (content.xml).
  #
  # Converts the XML structure into a Hash output consistent with the Zen format,
  # so callers do not need to worry about underlying file version differences.
  class LegacyParser
    # @param content_xml [String] raw content.xml string
    # @return [Array<Hash>] array of sheet hashes, structured identically to Zen format
    def self.parse(content_xml)
      if doctype_declaration?(content_xml)
        raise ParseError, 'DOCTYPE declarations are not supported in content.xml'
      end

      doc = REXML::Document.new(content_xml)
      root = doc.root

      raise ParseError, "content.xml missing root element" unless root

      sheets = []
      root.elements.each { |el| sheets << parse_sheet(el) if el.name == 'sheet' }

      raise ParseError, "No sheet elements found in content.xml" if sheets.empty?

      sheets
    rescue REXML::ParseException => e
      raise ParseError, "XML parse failed: #{e.message}"
    rescue RuntimeError => e
      if xml_security_runtime_error?(e)
        raise ParseError, "XML parse failed: #{e.message}"
      end

      raise
    end

    class << self
      private

      def doctype_declaration?(content_xml)
        scanner = StringScanner.new(content_xml.to_s)

        until scanner.eos?
          if scanner.scan(/<!--/)
            break unless scanner.skip_until(/-->/m)
          elsif scanner.scan(/<!\[CDATA\[/)
            break unless scanner.skip_until(/\]\]>/m)
          elsif scanner.scan(/<\?/)
            break unless scanner.skip_until(/\?>/m)
          elsif scanner.scan(/<!DOCTYPE\b/i)
            return true
          else
            scanner.getch
          end
        end

        false
      end

      def xml_security_runtime_error?(error)
        message = error.message.to_s.downcase
        message.include?('entity expansion') || message.include?('doctype')
      end

      def parse_sheet(sheet_el)
        result = compact_hash(
          'id' => sheet_el.attributes['id'],
          'class' => sheet_el.attributes['class'],
          'topicPositioning' => sheet_el.attributes['topic-positioning'],
          'topicOverlapping' => sheet_el.attributes['topic-overlapping']
        )

        # Sheet title: prefer <title> child element, fall back to name attribute
        title_el = child(sheet_el, 'title')
        result['title'] = title_el&.text || sheet_el.attributes['name'] || ''

        # Root topic
        topic_el = child(sheet_el, 'topic')
        result['rootTopic'] = parse_topic(topic_el) if topic_el

        # Relationships
        relationships = parse_relationships(sheet_el)
        result['relationships'] = relationships unless relationships.empty?

        result
      end

      def parse_topic(topic_el)
        result = compact_hash(
          'id' => topic_el.attributes['id'],
          'class' => topic_el.attributes['class'],
          'branch' => topic_el.attributes['branch'],
          'width' => topic_el.attributes['width'],
          'styleId' => topic_el.attributes['style-id']
        )

        # Title
        title_el = child(topic_el, 'title')
        result['title'] = title_el&.text || ''

        # Structure class (layout type)
        sc = topic_el.attributes['structure-class']
        result['structureClass'] = sc if sc

        position = parse_position(topic_el)
        result['position'] = position if position

        image = parse_image(topic_el)
        result['image'] = image if image

        # Hyperlink
        href = topic_el.attributes['xlink:href'] || topic_el.attributes['href']
        result['href'] = href if href

        # Children topics
        children_hash = parse_children(topic_el)
        result['children'] = children_hash unless children_hash.empty?

        # Notes
        notes = parse_notes(topic_el)
        result['notes'] = notes if notes

        # Labels
        labels = parse_labels(topic_el)
        result['labels'] = labels unless labels.empty?

        # Markers / icons
        markers = parse_markers(topic_el)
        result['markers'] = markers unless markers.empty?

        boundaries = parse_boundaries(topic_el)
        result['boundaries'] = boundaries unless boundaries.empty?

        summaries = parse_summaries(topic_el)
        result['summaries'] = summaries unless summaries.empty?

        result
      end

      def parse_children(topic_el)
        children_el = child(topic_el, 'children')
        return {} unless children_el

        result = {}
        children_el.elements.each do |topics_el|
          next unless topics_el.name == 'topics'

          type = topics_el.attributes['type'] || 'attached'
          topic_list = []
          topics_el.elements.each do |t|
            topic_list << parse_topic(t) if t.name == 'topic'
          end
          result[type] = topic_list unless topic_list.empty?
        end
        result
      end

      def parse_notes(topic_el)
        notes_el = child(topic_el, 'notes')
        return nil unless notes_el

        result = {}

        plain_el = child(notes_el, 'plain')
        result['plain'] = { 'content' => plain_el.text } if plain_el&.text

        html_el = child(notes_el, 'html')
        if html_el
          text = collect_text(html_el).strip
          result['html'] = { 'content' => text } unless text.empty?
        end

        result.empty? ? nil : result
      end

      def parse_labels(topic_el)
        labels_el = child(topic_el, 'labels')
        return [] unless labels_el

        labels = []
        labels_el.elements.each do |el|
          labels << el.text if el.name == 'label' && el.text
        end
        labels
      end

      def parse_markers(topic_el)
        refs_el = child(topic_el, 'marker-refs')
        return [] unless refs_el

        markers = []
        refs_el.elements.each do |el|
          next unless el.name == 'marker-ref'
          marker_id = el.attributes['marker-id']
          markers << { 'markerId' => marker_id } if marker_id
        end
        markers
      end

      def parse_relationships(sheet_el)
        rels_el = child(sheet_el, 'relationships')
        return [] unless rels_el

        rels = []
        rels_el.elements.each do |el|
          next unless el.name == 'relationship'
          rel = compact_hash(
            'id' => el.attributes['id'],
            'class' => el.attributes['class'],
            'end1Id' => el.attributes['end1'] || el.attributes['end1-id'],
            'end2Id' => el.attributes['end2'] || el.attributes['end2-id']
          )
          title_el = child(el, 'title')
          rel['title'] = title_el.text if title_el&.text
          rels << rel
        end
        rels
      end

      def parse_position(topic_el)
        position_el = child(topic_el, 'position')
        return nil unless position_el

        compact_hash(
          'x' => position_el.attributes['x'],
          'y' => position_el.attributes['y']
        )
      end

      def parse_image(topic_el)
        image_el = child(topic_el, 'image')
        return nil unless image_el

        compact_hash(
          'src' => image_el.attributes['xlink:href'] || image_el.attributes['href'],
          'width' => image_el.attributes['width'],
          'height' => image_el.attributes['height']
        )
      end

      def parse_boundaries(topic_el)
        boundaries = []
        topic_el.elements.each do |el|
          next unless el.name == 'boundary'

          boundary = compact_hash(
            'id' => el.attributes['id'],
            'title' => child(el, 'title')&.text,
            'range' => el.attributes['range']
          )
          boundaries << boundary unless boundary.empty?
        end
        boundaries
      end

      def parse_summaries(topic_el)
        summaries = []
        topic_el.elements.each do |el|
          next unless el.name == 'summary'

          topic = child(el, 'topic')
          summary = compact_hash(
            'id' => el.attributes['id'],
            'topicId' => topic&.attributes&.[]('id'),
            'title' => topic ? child(topic, 'title')&.text : child(el, 'title')&.text,
            'range' => el.attributes['range']
          )
          summaries << summary unless summary.empty?
        end
        summaries
      end

      # Find the first child element with the given local name
      def child(parent, name)
        parent.elements.each { |e| return e if e.name == name }
        nil
      end

      # Recursively collect all text nodes within an element
      def collect_text(element)
        text = ''
        element.each_child do |node|
          case node
          when REXML::Text
            text += node.value
          when REXML::Element
            text += collect_text(node)
          end
        end
        text
      end

      def compact_hash(hash)
        hash.each_with_object({}) do |(key, value), memo|
          memo[key] = value unless value.nil? || value == ''
        end
      end
    end
  end
end
