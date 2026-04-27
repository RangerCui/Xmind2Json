# frozen_string_literal: true

require 'zip'
require 'json'
require 'tmpdir'

# Test fixture generator.
# Dynamically creates XMind files of various format versions via rubyzip,
# so no binary fixtures need to be committed.
module FixtureHelper
  # -- Zen format (content.json) --

  def create_zen_xmind(path, sheets)
    Zip::OutputStream.open(path) do |zos|
      zos.put_next_entry('content.json')
      zos.write(JSON.generate(sheets))
    end
    path
  end

  # Simple single-sheet Zen fixture data
  def zen_simple_sheets
    [
      {
        'id'    => 'sheet-001',
        'title' => 'Sheet 1',
        'rootTopic' => {
          'id'    => 'topic-root',
          'title' => 'Central Topic',
          'children' => {
            'attached' => [
              { 'id' => 'topic-1', 'title' => 'Main Topic 1' },
              { 'id' => 'topic-2', 'title' => 'Main Topic 2' }
            ]
          }
        }
      }
    ]
  end

  # Multi-sheet Zen fixture data
  def zen_multi_sheet_data
    [
      {
        'id'    => 'sheet-001',
        'title' => 'Sheet 1',
        'rootTopic' => {
          'id'    => 'topic-root-1',
          'title' => 'Root 1'
        }
      },
      {
        'id'    => 'sheet-002',
        'title' => 'Sheet 2',
        'rootTopic' => {
          'id'    => 'topic-root-2',
          'title' => 'Root 2'
        }
      }
    ]
  end

  # Zen fixture data with notes, labels, markers, and deep nesting
  def zen_rich_sheets
    [
      {
        'id'    => 'sheet-001',
        'title' => 'Rich Sheet',
        'rootTopic' => {
          'id'    => 'topic-root',
          'title' => 'Central Topic',
          'notes' => { 'plain' => { 'content' => 'Some notes here' } },
          'labels' => ['Label A'],
          'markers' => [{ 'markerId' => 'priority-1' }],
          'children' => {
            'attached' => [
              {
                'id'    => 'topic-1',
                'title' => 'Child with deep nesting',
                'children' => {
                  'attached' => [
                    {
                      'id'    => 'topic-1-1',
                      'title' => 'Grandchild',
                      'children' => {
                        'attached' => [
                          { 'id' => 'topic-1-1-1', 'title' => 'Great-grandchild' }
                        ]
                      }
                    }
                  ]
                }
              }
            ]
          }
        }
      }
    ]
  end

  # -- Legacy format (content.xml) --

  def create_legacy_xmind(path, xml_content)
    Zip::OutputStream.open(path) do |zos|
      zos.put_next_entry('content.xml')
      zos.write(xml_content)
      zos.put_next_entry('META-INF/manifest.xml')
      zos.write('<?xml version="1.0" encoding="UTF-8"?><manifest/>')
    end
    path
  end

  def legacy_simple_xml
    <<~XML
      <?xml version="1.0" encoding="UTF-8" standalone="no"?>
      <xmap-content xmlns="urn:xmind:xmap:xmlns:content:2.0" version="2.0">
        <sheet id="sheet-001">
          <topic id="topic-root" structure-class="org.xmind.ui.logic.right">
            <title>Central Topic</title>
            <children>
              <topics type="attached">
                <topic id="topic-1">
                  <title>Main Topic 1</title>
                </topic>
                <topic id="topic-2">
                  <title>Main Topic 2</title>
                </topic>
              </topics>
            </children>
          </topic>
          <title>Sheet 1</title>
        </sheet>
      </xmap-content>
    XML
  end

  def legacy_multi_sheet_xml
    <<~XML
      <?xml version="1.0" encoding="UTF-8" standalone="no"?>
      <xmap-content xmlns="urn:xmind:xmap:xmlns:content:2.0" version="2.0">
        <sheet id="sheet-001">
          <topic id="topic-root-1">
            <title>Root 1</title>
          </topic>
          <title>Sheet 1</title>
        </sheet>
        <sheet id="sheet-002">
          <topic id="topic-root-2">
            <title>Root 2</title>
          </topic>
          <title>Sheet 2</title>
        </sheet>
      </xmap-content>
    XML
  end

  def legacy_rich_xml
    <<~XML
      <?xml version="1.0" encoding="UTF-8" standalone="no"?>
      <xmap-content xmlns="urn:xmind:xmap:xmlns:content:2.0"
                    xmlns:xlink="http://www.w3.org/1999/xlink"
                    xmlns:xhtml="http://www.w3.org/1999/xhtml"
                    version="2.0">
        <sheet id="sheet-001">
          <topic id="topic-root" structure-class="org.xmind.ui.map.clockwise"
                 xlink:href="https://example.com">
            <title>Central Topic</title>
            <notes>
              <plain>Plain text note</plain>
              <html><xhtml:p>HTML note content</xhtml:p></html>
            </notes>
            <labels>
              <label>Important</label>
              <label>Review</label>
            </labels>
            <marker-refs>
              <marker-ref marker-id="priority-1"/>
              <marker-ref marker-id="task-done"/>
            </marker-refs>
            <children>
              <topics type="attached">
                <topic id="topic-1">
                  <title>Child Topic</title>
                  <children>
                    <topics type="attached">
                      <topic id="topic-1-1">
                        <title>Grandchild Topic</title>
                        <children>
                          <topics type="attached">
                            <topic id="topic-1-1-1">
                              <title>Great-grandchild</title>
                            </topic>
                          </topics>
                        </children>
                      </topic>
                    </topics>
                  </children>
                </topic>
              </topics>
              <topics type="detached">
                <topic id="topic-floating">
                  <title>Floating Topic</title>
                </topic>
              </topics>
            </children>
          </topic>
          <title>Rich Sheet</title>
          <relationships>
            <relationship id="rel-1" end1="topic-root" end2="topic-1">
              <title>Related</title>
            </relationship>
          </relationships>
        </sheet>
      </xmap-content>
    XML
  end

  def legacy_deep_nesting_xml
    <<~XML
      <?xml version="1.0" encoding="UTF-8" standalone="no"?>
      <xmap-content xmlns="urn:xmind:xmap:xmlns:content:2.0" version="2.0">
        <sheet id="sheet-001">
          <topic id="level-0">
            <title>Level 0</title>
            <children>
              <topics type="attached">
                <topic id="level-1">
                  <title>Level 1</title>
                  <children>
                    <topics type="attached">
                      <topic id="level-2">
                        <title>Level 2</title>
                        <children>
                          <topics type="attached">
                            <topic id="level-3">
                              <title>Level 3</title>
                              <children>
                                <topics type="attached">
                                  <topic id="level-4">
                                    <title>Level 4</title>
                                  </topic>
                                </topics>
                              </children>
                            </topic>
                          </topics>
                        </children>
                      </topic>
                    </topics>
                  </children>
                </topic>
              </topics>
            </children>
          </topic>
          <title>Deep Nesting</title>
        </sheet>
      </xmap-content>
    XML
  end

  # -- Error scenario fixtures --

  def create_xmind_with_entries(path, entries)
    Zip::OutputStream.open(path) do |zos|
      entries.each do |name, content|
        zos.put_next_entry(name)
        zos.write(content)
      end
    end
    path
  end

  def upload_like(path)
    payload = File.binread(path)

    Struct.new(:payload) do
      def read
        payload
      end

      def rewind
        nil
      end
    end.new(payload)
  end

  def create_empty_zip(path)
    Zip::OutputStream.open(path) do |zos|
      zos.put_next_entry('dummy.txt')
      zos.write('not an xmind file')
    end
    path
  end

  def create_non_zip_file(path)
    File.write(path, 'this is not a zip file at all')
    path
  end
end
