# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # USER_MANUAL.md ships with the plugin and is shown inside Redmine (the settings
  # page dialog and /agile/manual), so one file serves both. Redmine's CommonMark
  # formatter renders headings without ids, which leaves the manual's own table of
  # contents pointing at nothing; the ids are added here, matching the anchors the
  # document already carries.
  module UserManual
    PATH = File.expand_path('../../USER_MANUAL.md', __dir__).freeze

    def self.html
      source = File.read(PATH, encoding: 'utf-8')
      rendered = Redmine::WikiFormatting.to_html(::Setting.text_formatting, source)
      document = Nokogiri::HTML::DocumentFragment.parse(rendered)
      document.css('h2').each { |heading| heading['id'] = slug(heading.text) }
      document.to_html.html_safe
    end

    # GitHub's heading anchor: lower case, punctuation dropped, spaces to hyphens.
    # "22. Methodology profile" becomes "22-methodology-profile", which is what the
    # Contents list in the manual links to.
    def self.slug(text)
      text.to_s.downcase.tr('^a-z0-9 _-', '').strip.tr(' ', '-')
    end
  end
end
