# frozen_string_literal: true

require 'spec_helper'

RSpec.describe XmindToJson::LegacyParser do
  describe '.parse' do
    context 'single sheet with simple structure' do
      let(:xml) do
        <<~XML
          <?xml version="1.0" encoding="UTF-8" standalone="no"?>
          <xmap-content xmlns="urn:xmind:xmap:xmlns:content:2.0" version="2.0">
            <sheet id="sheet-001">
              <topic id="topic-root" structure-class="org.xmind.ui.logic.right">
                <title>Central Topic</title>
                <children>
                  <topics type="attached">
                    <topic id="topic-1"><title>Main Topic 1</title></topic>
                    <topic id="topic-2"><title>Main Topic 2</title></topic>
                  </topics>
                </children>
              </topic>
              <title>Sheet 1</title>
            </sheet>
          </xmap-content>
        XML
      end

      it 'returns an array containing one sheet' do
        result = described_class.parse(xml)
        expect(result).to be_an(Array)
        expect(result.size).to eq(1)
      end

      it 'parses sheet id and title correctly' do
        sheet = described_class.parse(xml).first
        expect(sheet['id']).to eq('sheet-001')
        expect(sheet['title']).to eq('Sheet 1')
      end

      it 'parses rootTopic correctly' do
        root = described_class.parse(xml).first['rootTopic']
        expect(root['id']).to eq('topic-root')
        expect(root['title']).to eq('Central Topic')
        expect(root['structureClass']).to eq('org.xmind.ui.logic.right')
      end

      it 'parses child topics correctly' do
        children = described_class.parse(xml).first['rootTopic']['children']['attached']
        expect(children.size).to eq(2)
        expect(children[0]['id']).to eq('topic-1')
        expect(children[0]['title']).to eq('Main Topic 1')
        expect(children[1]['title']).to eq('Main Topic 2')
      end
    end

    context 'multiple sheets' do
      let(:xml) do
        <<~XML
          <?xml version="1.0" encoding="UTF-8" standalone="no"?>
          <xmap-content xmlns="urn:xmind:xmap:xmlns:content:2.0" version="2.0">
            <sheet id="sheet-001">
              <topic id="r1"><title>Root 1</title></topic>
              <title>Sheet 1</title>
            </sheet>
            <sheet id="sheet-002">
              <topic id="r2"><title>Root 2</title></topic>
              <title>Sheet 2</title>
            </sheet>
            <sheet id="sheet-003">
              <topic id="r3"><title>Root 3</title></topic>
              <title>Sheet 3</title>
            </sheet>
          </xmap-content>
        XML
      end

      it 'returns the correct number of sheets' do
        expect(described_class.parse(xml).size).to eq(3)
      end

      it 'preserves sheet order' do
        titles = described_class.parse(xml).map { |s| s['title'] }
        expect(titles).to eq(['Sheet 1', 'Sheet 2', 'Sheet 3'])
      end
    end

    context 'rich structure: notes, labels, markers, hyperlinks' do
      let(:xml) do
        <<~XML
          <?xml version="1.0" encoding="UTF-8" standalone="no"?>
          <xmap-content xmlns="urn:xmind:xmap:xmlns:content:2.0"
                        xmlns:xlink="http://www.w3.org/1999/xlink"
                        xmlns:xhtml="http://www.w3.org/1999/xhtml"
                        version="2.0">
            <sheet id="sheet-001">
              <topic id="topic-root" xlink:href="https://example.com">
                <title>Central Topic</title>
                <notes>
                  <plain>Plain text note</plain>
                  <html><xhtml:p>HTML note</xhtml:p></html>
                </notes>
                <labels>
                  <label>Important</label>
                  <label>Review</label>
                </labels>
                <marker-refs>
                  <marker-ref marker-id="priority-1"/>
                  <marker-ref marker-id="task-done"/>
                </marker-refs>
              </topic>
              <title>Rich Sheet</title>
            </sheet>
          </xmap-content>
        XML
      end

      it 'parses hyperlinks' do
        root = described_class.parse(xml).first['rootTopic']
        expect(root['href']).to eq('https://example.com')
      end

      it 'parses plain text notes' do
        root = described_class.parse(xml).first['rootTopic']
        expect(root['notes']['plain']['content']).to eq('Plain text note')
      end

      it 'parses HTML notes' do
        root = described_class.parse(xml).first['rootTopic']
        expect(root['notes']['html']['content']).to include('HTML note')
      end

      it 'parses labels' do
        root = described_class.parse(xml).first['rootTopic']
        expect(root['labels']).to eq(%w[Important Review])
      end

      it 'parses markers' do
        root = described_class.parse(xml).first['rootTopic']
        expect(root['markers'].size).to eq(2)
        expect(root['markers'][0]['markerId']).to eq('priority-1')
        expect(root['markers'][1]['markerId']).to eq('task-done')
      end
    end

    context 'attached and detached children' do
      let(:xml) do
        <<~XML
          <?xml version="1.0" encoding="UTF-8" standalone="no"?>
          <xmap-content xmlns="urn:xmind:xmap:xmlns:content:2.0" version="2.0">
            <sheet id="sheet-001">
              <topic id="root">
                <title>Root</title>
                <children>
                  <topics type="attached">
                    <topic id="a1"><title>Attached 1</title></topic>
                  </topics>
                  <topics type="detached">
                    <topic id="d1"><title>Detached 1</title></topic>
                  </topics>
                </children>
              </topic>
              <title>Mixed</title>
            </sheet>
          </xmap-content>
        XML
      end

      it 'parses attached and detached children separately' do
        root = described_class.parse(xml).first['rootTopic']
        expect(root['children']['attached'].size).to eq(1)
        expect(root['children']['attached'][0]['title']).to eq('Attached 1')
        expect(root['children']['detached'].size).to eq(1)
        expect(root['children']['detached'][0]['title']).to eq('Detached 1')
      end
    end

    context 'deeply nested children' do
      let(:xml) do
        <<~XML
          <?xml version="1.0" encoding="UTF-8" standalone="no"?>
          <xmap-content xmlns="urn:xmind:xmap:xmlns:content:2.0" version="2.0">
            <sheet id="s1">
              <topic id="l0">
                <title>Level 0</title>
                <children>
                  <topics type="attached">
                    <topic id="l1">
                      <title>Level 1</title>
                      <children>
                        <topics type="attached">
                          <topic id="l2">
                            <title>Level 2</title>
                            <children>
                              <topics type="attached">
                                <topic id="l3">
                                  <title>Level 3</title>
                                  <children>
                                    <topics type="attached">
                                      <topic id="l4"><title>Level 4</title></topic>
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
              <title>Deep</title>
            </sheet>
          </xmap-content>
        XML
      end

      it 'recursively parses down to the deepest level' do
        root = described_class.parse(xml).first['rootTopic']
        current = root
        (1..4).each do |level|
          current = current['children']['attached'].first
          expect(current['title']).to eq("Level #{level}")
        end
      end
    end

    context 'relationships' do
      let(:xml) do
        <<~XML
          <?xml version="1.0" encoding="UTF-8" standalone="no"?>
          <xmap-content xmlns="urn:xmind:xmap:xmlns:content:2.0" version="2.0">
            <sheet id="s1">
              <topic id="t1"><title>Topic 1</title></topic>
              <title>With Rels</title>
              <relationships>
                <relationship id="rel-1" end1="t1" end2="t2">
                  <title>Link</title>
                </relationship>
              </relationships>
            </sheet>
          </xmap-content>
        XML
      end

      it 'parses relationships' do
        sheet = described_class.parse(xml).first
        expect(sheet['relationships'].size).to eq(1)
        rel = sheet['relationships'].first
        expect(rel['id']).to eq('rel-1')
        expect(rel['end1Id']).to eq('t1')
        expect(rel['end2Id']).to eq('t2')
        expect(rel['title']).to eq('Link')
      end
    end


    context 'modern metadata preserved from legacy XML' do
      let(:xml) do
        <<~XML
          <?xml version="1.0" encoding="UTF-8" standalone="no"?>
          <xmap-content xmlns="urn:xmind:xmap:xmlns:content:2.0"
                        xmlns:xlink="http://www.w3.org/1999/xlink"
                        version="2.0">
            <sheet id="s1" class="sheet" topic-positioning="fixed" topic-overlapping="overlap">
              <topic id="root" class="topic" branch="folded" width="240" style-id="style-1">
                <title>Root</title>
                <position x="120" y="80"/>
                <image xlink:href="xap:resources/image.png" width="320" height="180"/>
              </topic>
              <title>Metadata</title>
            </sheet>
          </xmap-content>
        XML
      end

      it 'keeps sheet and topic attributes used by newer XMind exports' do
        sheet = described_class.parse(xml).first
        root = sheet['rootTopic']

        expect(sheet['class']).to eq('sheet')
        expect(sheet['topicPositioning']).to eq('fixed')
        expect(sheet['topicOverlapping']).to eq('overlap')
        expect(root['class']).to eq('topic')
        expect(root['branch']).to eq('folded')
        expect(root['width']).to eq('240')
        expect(root['styleId']).to eq('style-1')
        expect(root['position']).to eq({ 'x' => '120', 'y' => '80' })
        expect(root['image']).to eq({ 'src' => 'xap:resources/image.png', 'width' => '320', 'height' => '180' })
      end
    end

    context 'boundary and summary metadata' do
      let(:xml) do
        <<~XML
          <?xml version="1.0" encoding="UTF-8" standalone="no"?>
          <xmap-content xmlns="urn:xmind:xmap:xmlns:content:2.0" version="2.0">
            <sheet id="s1">
              <topic id="root">
                <title>Root</title>
                <boundary id="boundary-1" range="(0,1)">
                  <title>Group A</title>
                </boundary>
                <summary id="summary-1" range="(0,1)">
                  <topic id="summary-topic"><title>Summary A</title></topic>
                </summary>
              </topic>
              <title>Metadata</title>
            </sheet>
          </xmap-content>
        XML
      end

      it 'parses boundaries' do
        root = described_class.parse(xml).first['rootTopic']
        expect(root['boundaries']).to eq([
          { 'id' => 'boundary-1', 'title' => 'Group A', 'range' => '(0,1)' }
        ])
      end

      it 'parses summaries' do
        root = described_class.parse(xml).first['rootTopic']
        expect(root['summaries']).to eq([
          { 'id' => 'summary-1', 'topicId' => 'summary-topic', 'title' => 'Summary A', 'range' => '(0,1)' }
        ])
      end
    end

    context 'sheet title from name attribute' do
      let(:xml) do
        <<~XML
          <?xml version="1.0" encoding="UTF-8" standalone="no"?>
          <xmap-content xmlns="urn:xmind:xmap:xmlns:content:2.0" version="2.0">
            <sheet id="s1" name="From Attribute">
              <topic id="t1"><title>Root</title></topic>
            </sheet>
          </xmap-content>
        XML
      end

      it 'falls back to name attribute when <title> element is missing' do
        sheet = described_class.parse(xml).first
        expect(sheet['title']).to eq('From Attribute')
      end
    end

    context 'error handling' do
      it 'raises ParseError for invalid XML' do
        expect { described_class.parse('<<<not xml>>>') }
          .to raise_error(XmindToJson::ParseError)
      end

      it 'raises ParseError for XML with DOCTYPE/entity declarations' do
        xml = <<~XML
          <?xml version="1.0" encoding="UTF-8"?>
          <!DOCTYPE xmap-content [
            <!ENTITY xxe "bad">
          ]>
          <xmap-content xmlns="urn:xmind:xmap:xmlns:content:2.0" version="2.0">
            <sheet id="s1">
              <topic id="t1"><title>&xxe;</title></topic>
              <title>Sheet</title>
            </sheet>
          </xmap-content>
        XML

        expect { described_class.parse(xml) }
          .to raise_error(XmindToJson::ParseError, /DOCTYPE declarations are not supported/)
      end

      it 'parses successfully when <!DOCTYPE appears only in escaped text, comments, or CDATA' do
        xml = <<~XML
          <?xml version="1.0" encoding="UTF-8"?>
          <xmap-content xmlns="urn:xmind:xmap:xmlns:content:2.0" version="2.0">
            <!-- <!DOCTYPE harmless comment --> 
            <sheet id="s1">
              <topic id="t1">
                <title>Escaped &lt;!DOCTYPE text</title>
                <notes>
                  <html><![CDATA[<!DOCTYPE harmless cdata>]]></html>
                </notes>
              </topic>
              <title>Sheet</title>
            </sheet>
          </xmap-content>
        XML

        sheet = described_class.parse(xml).first

        expect(sheet['rootTopic']['title']).to eq('Escaped <!DOCTYPE text')
        expect(sheet['rootTopic']['notes']['html']['content']).to eq('<!DOCTYPE harmless cdata>')
      end

      it 'raises ParseError when no sheet elements are found' do
        xml = '<?xml version="1.0"?><xmap-content/>'
        expect { described_class.parse(xml) }
          .to raise_error(XmindToJson::ParseError, /No sheet elements found/)
      end
    end
  end
end
