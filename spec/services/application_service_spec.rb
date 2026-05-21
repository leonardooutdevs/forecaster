require 'rails_helper'

RSpec.describe ApplicationService do
  describe '.call' do
    subject(:result) { subclass.call(21) }

    let(:subclass) do
      Class.new(described_class) do
        def initialize(value)
          super()
          @value = value
        end

        def call
          @value * 2
        end
      end
    end

    it 'forwards arguments to a new subclass instance and calls #call' do
      expect(result).to eq(42)
    end
  end
end
