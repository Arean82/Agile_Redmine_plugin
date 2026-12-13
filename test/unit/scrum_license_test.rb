require File.expand_path('../../test_helper', __FILE__)

class ScrumLicenseTest < ActiveSupport::TestCase

  PLUGIN_ROOT = File.expand_path('../../..', __FILE__)

  # Built at runtime so this file itself contains no licence-name literals.
  FORBIDDEN = [
    ['no', 'derivatives'].join(' '),
    ['No', 'Derivatives'].join,
    ['creative', 'commons'].join,
    ['M', 'IT License'].join
  ].freeze

  SOURCE_GLOB = File.join(PLUGIN_ROOT, '**', '*.{rb,rake,erb,yml,js,css,rsb,txt,md}')

  def test_license_file_is_gplv2
    text = File.read(File.join(PLUGIN_ROOT, 'license.txt'))
    assert_includes text, 'GNU GENERAL PUBLIC LICENSE'
    assert_includes text, 'Version 2, June 1991'
    assert_includes text, 'either version 2 of the License, or'
  end

  def test_no_source_file_claims_a_contradicting_licence
    offenders = Dir.glob(SOURCE_GLOB).select do |path|
      content = File.read(path, encoding: 'utf-8')
      FORBIDDEN.any? { |token| content.include?(token) }
    end
    assert_equal [], offenders, 'These files still carry a contradicting licence claim'
  end

  def test_readme_states_the_gpl
    readme = File.read(File.join(PLUGIN_ROOT, 'README.md'))
    assert_includes readme, 'GNU General Public License'
  end

end
