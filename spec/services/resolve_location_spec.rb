require 'rails_helper'

RSpec.describe ResolveLocation do
  describe ResolveLocation::ZipCode do
    describe '#us?' do
      subject(:result) { zip_code.us? }

      context 'when format is :us' do
        let(:zip_code) { described_class.new(digits: '94103', format: :us) }

        it { is_expected.to be true }
      end

      context 'when format is :br' do
        let(:zip_code) { described_class.new(digits: '02071000', format: :br) }

        it { is_expected.to be false }
      end
    end

    describe '#br?' do
      subject(:result) { zip_code.br? }

      context 'when format is :br' do
        let(:zip_code) { described_class.new(digits: '02071000', format: :br) }

        it { is_expected.to be true }
      end

      context 'when format is :us' do
        let(:zip_code) { described_class.new(digits: '94103', format: :us) }

        it { is_expected.to be false }
      end
    end
  end

  describe '.call' do
    describe 'call' do
      subject(:result) { described_class.call(address, hint) }

      let(:us_zip) { described_class::ZipCode.new(digits: '94103', format: :us) }
      let(:br_zip) { described_class::ZipCode.new(digits: '01304001', format: :br) }

      context 'when hint is a valid US zip' do
        let(:address) { 'whatever text' }
        let(:hint) { '94103' }

        it do
          expect(result).to eq(
            described_class::Location.new(zip_code: us_zip, latitude: nil, longitude: nil)
          )
        end
      end

      context 'when hint is a BR zip with dash' do
        let(:address) { 'whatever' }
        let(:hint) { '01304-001' }

        it do
          expect(result).to eq(
            described_class::Location.new(zip_code: br_zip, latitude: nil, longitude: nil)
          )
        end
      end

      context 'when hint is invalid and address contains a BR zip' do
        let(:address) { 'Rua Augusta, São Paulo, 01304-001' }
        let(:hint) { 'xxx' }

        it do
          expect(result).to eq(
            described_class::Location.new(zip_code: br_zip, latitude: nil, longitude: nil)
          )
        end
      end

      context 'when hint is nil and address contains a US zip' do
        let(:address) { 'Mission St 94103, San Francisco' }
        let(:hint) { nil }

        it do
          expect(result).to eq(
            described_class::Location.new(zip_code: us_zip, latitude: nil, longitude: nil)
          )
        end
      end

      context 'when hint is empty and address has only short digit sequences' do
        let(:address) { 'apt 123 floor 4' }
        let(:hint) { '' }

        before { Geocoder::Lookup::Test.add_stub(address, []) }

        it { is_expected.to be_nil }
      end

      context 'when hint is invalid and address has no zip but geocoder resolves it' do
        let(:address) { 'Times Square, New York' }
        let(:hint) { 'not a zip' }

        before do
          Geocoder::Lookup::Test.add_stub(
            address,
            [{ 'postal_code' => '10036', 'latitude' => 40.758, 'longitude' => -73.985 }]
          )
        end

        it do
          expect(result).to eq(
            described_class::Location.new(
              zip_code: described_class::ZipCode.new(digits: '10036', format: :us),
              latitude: 40.758,
              longitude: -73.985
            )
          )
        end
      end

      context 'when address is empty and hint is invalid' do
        let(:address) { '' }
        let(:hint) { 'xxx' }

        it { is_expected.to be_nil }
      end

      context 'when address is empty and hint is nil' do
        let(:address) { '' }
        let(:hint) { nil }

        it { is_expected.to be_nil }
      end

      context 'when geocoder returns no results' do
        let(:address) { 'gibberish address text' }
        let(:hint) { nil }

        before { Geocoder::Lookup::Test.add_stub(address, []) }

        it { is_expected.to be_nil }
      end

      context 'when geocoder returns no postal_code and reverse also returns none' do
        let(:address) { 'somewhere with no postcode' }
        let(:hint) { nil }

        before do
          Geocoder::Lookup::Test.add_stub(address, [{ 'latitude' => 40.758, 'longitude' => -73.985 }])
          Geocoder::Lookup::Test.add_stub([40.758, -73.985], [])
        end

        it { is_expected.to be_nil }
      end

      context 'when forward geocoder lacks postal_code but reverse provides one' do
        let(:address) { 'Florianópolis, SC' }
        let(:hint) { nil }
        let(:expected_zip) { described_class::ZipCode.new(digits: '88010100', format: :br) }

        before do
          Geocoder::Lookup::Test.add_stub(address, [{ 'latitude' => -27.59, 'longitude' => -48.55 }])
          Geocoder::Lookup::Test.add_stub([-27.59, -48.55], [{ 'postal_code' => '88010-100' }])
        end

        it do
          expect(result).to eq(
            described_class::Location.new(zip_code: expected_zip, latitude: -27.59, longitude: -48.55)
          )
        end
      end

      context 'when reverse geocoder raises an error' do
        let(:address) { 'somewhere flaky' }
        let(:hint) { nil }

        before do
          Geocoder::Lookup::Test.add_stub(address, [{ 'latitude' => 1.0, 'longitude' => 2.0 }])
          allow(Geocoder).to receive(:search).with([1.0, 2.0]).and_raise(Geocoder::Error)
          allow(Geocoder).to receive(:search).with(address).and_call_original
        end

        it { is_expected.to be_nil }
      end

      context 'when geocoder returns a result with unparseable postal_code' do
        let(:address) { 'somewhere with weird zip' }
        let(:hint) { nil }

        before do
          Geocoder::Lookup::Test.add_stub(
            address,
            [{ 'postal_code' => 'XYZ', 'latitude' => 40.758, 'longitude' => -73.985 }]
          )
          Geocoder::Lookup::Test.add_stub([40.758, -73.985], [])
        end

        it { is_expected.to be_nil }
      end

      context 'when geocoder raises an error' do
        let(:address) { 'breaks the lookup' }
        let(:hint) { nil }

        before { allow(Geocoder).to receive(:search).and_raise(Geocoder::Error) }

        it { is_expected.to be_nil }
      end

      context 'when hint is valid and address also has a zip' do
        let(:address) { 'Times Square, NY 10036' }
        let(:hint) { '94103' }

        it 'prefers the hint over regex extraction' do
          expect(result.zip_code).to eq(us_zip)
        end
      end
    end
  end
end
