require 'rails_helper'

RSpec.describe 'SPA dark mode toggle', type: :system do
  specify 'clicking toggle adds dark class to html and persists in localStorage' do
    visit '/'

    find('button[data-action="click->dark-mode#toggle"]').click

    has_dark = page.evaluate_script("document.documentElement.classList.contains('dark')")
    stored = page.evaluate_script("localStorage.getItem('forecaster:theme')")
    expect(has_dark).to be(true)
    expect(stored).to eq('dark')
  end

  specify 'clicking toggle twice returns to light mode and persists' do
    visit '/'

    find('button[data-action="click->dark-mode#toggle"]').click
    find('button[data-action="click->dark-mode#toggle"]').click

    has_dark = page.evaluate_script("document.documentElement.classList.contains('dark')")
    stored = page.evaluate_script("localStorage.getItem('forecaster:theme')")
    expect(has_dark).to be(false)
    expect(stored).to eq('light')
  end
end
