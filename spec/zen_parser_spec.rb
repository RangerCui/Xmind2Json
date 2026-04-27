# frozen_string_literal: true

require 'spec_helper'

RSpec.describe XmindToJson::ZenParser do
  describe '.parse' do
    context 'single sheet with simple structure' do
      let(:json_str) do
        JSON.generate([
          {
            'id'    => 'sheet-001',
            'title' => 'Sheet 1',
            'rootTopic' => {
              'id'    => 'root',
              'title' => 'Central Topic',
              'children' => {
                'attached' => [
                  { 'id' => 't1', 'title' => 'Topic 1' },
                  { 'id' => 't2', 'title' => 'Topic 2' }
                ]
              }
            }
          }
        ])
      end

      it 'returns an array containing one sheet' do
        result = described_class.parse(json_str)
        expect(result).to be_an(Array)
        expect(result.size).to eq(1)
      end

      it 'parses sheet id and title correctly' do
        sheet = described_class.parse(json_str).first
        expect(sheet['id']).to eq('sheet-001')
        expect(sheet['title']).to eq('Sheet 1')
      end

      it 'parses rootTopic and its children correctly' do
        root = described_class.parse(json_str).first['rootTopic']
        expect(root['title']).to eq('Central Topic')
        children = root['children']['attached']
        expect(children.size).to eq(2)
        expect(children.map { |c| c['title'] }).to eq(['Topic 1', 'Topic 2'])
      end
    end

    context 'multiple sheets' do
      let(:json_str) do
        JSON.generate([
          { 'id' => 's1', 'title' => 'First',  'rootTopic' => { 'id' => 'r1', 'title' => 'R1' } },
          { 'id' => 's2', 'title' => 'Second', 'rootTopic' => { 'id' => 'r2', 'title' => 'R2' } },
          { 'id' => 's3', 'title' => 'Third',  'rootTopic' => { 'id' => 'r3', 'title' => 'R3' } }
        ])
      end

      it 'returns the correct number of sheets' do
        result = described_class.parse(json_str)
        expect(result.size).to eq(3)
      end

      it 'preserves sheet order' do
        titles = described_class.parse(json_str).map { |s| s['title'] }
        expect(titles).to eq(%w[First Second Third])
      end
    end

    context 'rich structure with notes, labels, and markers' do
      let(:json_str) do
        JSON.generate([
          {
            'id'    => 'sheet-001',
            'title' => 'Rich',
            'rootTopic' => {
              'id'      => 'root',
              'title'   => 'Central',
              'notes'   => { 'plain' => { 'content' => 'A note' } },
              'labels'  => ['Priority', 'Review'],
              'markers' => [{ 'markerId' => 'priority-1' }],
              'href'    => 'https://example.com'
            }
          }
        ])
      end

      it 'preserves notes field' do
        root = described_class.parse(json_str).first['rootTopic']
        expect(root['notes']['plain']['content']).to eq('A note')
      end

      it 'preserves labels field' do
        root = described_class.parse(json_str).first['rootTopic']
        expect(root['labels']).to eq(['Priority', 'Review'])
      end

      it 'preserves markers field' do
        root = described_class.parse(json_str).first['rootTopic']
        expect(root['markers'].first['markerId']).to eq('priority-1')
      end

      it 'preserves href field' do
        root = described_class.parse(json_str).first['rootTopic']
        expect(root['href']).to eq('https://example.com')
      end
    end

    context 'deeply nested children' do
      let(:json_str) do
        JSON.generate([
          {
            'id'    => 's1',
            'title' => 'Deep',
            'rootTopic' => {
              'id'    => 'l0',
              'title' => 'Level 0',
              'children' => {
                'attached' => [
                  {
                    'id'    => 'l1',
                    'title' => 'Level 1',
                    'children' => {
                      'attached' => [
                        {
                          'id'    => 'l2',
                          'title' => 'Level 2',
                          'children' => {
                            'attached' => [
                              { 'id' => 'l3', 'title' => 'Level 3' }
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
        ])
      end

      it 'preserves all nesting levels' do
        root = described_class.parse(json_str).first['rootTopic']
        l1 = root['children']['attached'].first
        l2 = l1['children']['attached'].first
        l3 = l2['children']['attached'].first
        expect(l3['title']).to eq('Level 3')
      end
    end

    context 'normalizing newer content.json variants' do
      it 'accepts a top-level sheets wrapper used by some exports' do
        json = JSON.generate('sheets' => zen_simple_sheets)

        result = described_class.parse(json)

        expect(result.first['rootTopic']['title']).to eq('Central Topic')
      end

      it 'normalizes child arrays, string notes, label hashes, marker ids, and relationship endpoints' do
        json = JSON.generate([
          {
            'id' => 'sheet-001',
            'title' => 'Variant Sheet',
            'relationships' => [{ 'id' => 'rel-1', 'end1' => 'root', 'end2' => 'child' }],
            'rootTopic' => {
              'id' => 'root',
              'title' => 'Root',
              'notes' => 'Plain note',
              'labels' => [{ 'title' => 'Todo' }],
              'markers' => ['priority-1'],
              'children' => [{ 'id' => 'child', 'title' => 'Child' }]
            }
          }
        ])

        sheet = described_class.parse(json).first
        root = sheet['rootTopic']

        expect(root['notes']['plain']['content']).to eq('Plain note')
        expect(root['labels']).to eq(['Todo'])
        expect(root['markers']).to eq([{ 'markerId' => 'priority-1' }])
        expect(root['children']['attached'].first['title']).to eq('Child')
        expect(sheet['relationships'].first['end1Id']).to eq('root')
        expect(sheet['relationships'].first['end2Id']).to eq('child')
      end
    end

    context 'error handling' do
      it 'raises ParseError for invalid JSON' do
        expect { described_class.parse('not json {{{') }
          .to raise_error(XmindToJson::ParseError, /JSON parse failed/)
      end

      it 'raises ParseError when top-level is not an Array' do
        expect { described_class.parse('{"key": "value"}') }
          .to raise_error(XmindToJson::ParseError, /must be an Array/)
      end

      it 'returns an empty array for empty JSON array' do
        expect(described_class.parse('[]')).to eq([])
      end
    end
  end
end
