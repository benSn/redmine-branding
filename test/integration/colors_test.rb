# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

class ColorsTest < Redmine::IntegrationTest
  include RedmineBranding::TestHelper

  fixtures :users, :email_addresses, :user_preferences, :roles, :members, :member_roles,
           :projects, :enabled_modules, :trackers, :projects_trackers, :issue_statuses,
           :issues, :enumerations, :workflows

  def setup
    reset_branding
  end

  def teardown
    reset_branding
  end

  # --- Kopf ------------------------------------------------------------------

  def test_ohne_farben_keine_ausgabe_im_kopf
    get '/projects'
    assert_select 'style#branding-colors', 0
    assert_select 'link[rel=stylesheet][href*="redmine_branding/branding"]', 0
  end

  def test_primaerfarbe_als_css_variablen
    RedmineBranding::Settings.write('primary_color' => '#1D4ED8')
    get '/projects'
    style = css_select('style#branding-colors').first
    assert style, 'Style fehlt'
    assert_includes style.text, '--branding-primary: #1d4ed8;'
    assert_includes style.text, '--branding-primary-text: #ffffff;'
    assert_match(/--branding-primary-hover: #\h{6};/, style.text)
    assert_includes style.text, 'html:not([data-branding-colors="theme"])'
    assert_select 'link[rel=stylesheet][href*="redmine_branding/branding"]'
  end

  def test_primaerfarbe_fuer_checkboxen
    RedmineBranding::Settings.write('primary_color' => '#1d4ed8')
    get '/projects'
    text = css_select('style#branding-colors').first.text
    assert_includes text, 'html:not([data-branding-colors="theme"]) { accent-color: var(--branding-primary); }'
    assert_includes text, 'html:not([data-branding-colors="theme"]) .pagination ul.pages li.current {'
    assert_match(/--branding-primary-check: url\("data:image\/svg\+xml,[^"]*%23ffffff[^"]*"\);/, text)
    assert_match(/--branding-primary-dash: url\("data:image\/svg\+xml,[^"]*"\);/, text)
  end

  def test_linkfarbe_als_css_variablen
    RedmineBranding::Settings.write('link_color' => '#B91C1C')
    get '/projects'
    text = css_select('style#branding-colors').first.text
    assert_includes text, '--branding-link: #b91c1c;'
    assert_match(/--branding-link-hover: #\h{6};/, text)
    assert_includes text, ':where(html:not([data-branding-colors="theme"])) a:link'
    assert_not_includes text, '--branding-primary'
  end

  def test_helle_primaerfarbe_bekommt_dunkle_schrift
    RedmineBranding::Settings.write('primary_color' => '#facc15')
    get '/projects'
    text = css_select('style#branding-colors').first.text
    assert_includes text, '--branding-primary-text: #0a0a0a;'
    assert_includes text, '%230a0a0a'
  end

  def test_ungueltige_farbe_wird_ignoriert
    RedmineBranding::Settings.write('primary_color' => 'red;} body{display:none', 'link_color' => '</style>',
                                    'tracker_colors' => { '1' => 'url(x)', 'abc' => '#ff0000' })
    get '/projects'
    assert_select 'style#branding-colors', 0
  end

  # --- Tracker-Spalte ----------------------------------------------------------

  def test_tracker_mit_farbe_als_plakette
    RedmineBranding::Settings.write('tracker_colors' => { '1' => '#dc2626' })
    log_user('admin', 'admin')
    get '/issues', params: { set_filter: 1, c: %w[tracker subject] }
    assert_response :success

    assert_select 'tr.issue.tracker-1 td.tracker > span.branding-tracker.tracker-1', minimum: 1
    assert_select 'tr.issue.tracker-2 td.tracker span.branding-tracker', 0
    assert_includes css_select('style#branding-colors').first.text,
                    '.branding-tracker.tracker-1 { --branding-tracker: #dc2626; --branding-tracker-text: #ffffff; }'
  end

  def test_csv_bleibt_ohne_markup
    RedmineBranding::Settings.write('tracker_colors' => { '1' => '#dc2626' })
    log_user('admin', 'admin')
    get '/issues.csv', params: { set_filter: 1, c: %w[tracker subject] }
    assert_response :success
    assert_not_includes response.body, 'branding-tracker'
  end

  # --- Einstellungsseite -------------------------------------------------------

  def test_admin_speichert_farben
    log_user('admin', 'admin')
    get '/admin/branding'
    assert_select 'form#branding-colors-form input[type=color][name=primary_color]'
    assert_select 'form#branding-colors-form input[type=color][name=link_color]'
    assert_select 'form#branding-colors-form input[type=color][name="tracker_colors[1]"]'

    post '/admin/branding/colors', params: {
      primary_enabled: '1', primary_color: '#1D4ED8', link_enabled: '1', link_color: '#B91C1C',
      tracker_enabled: %w[1 3], tracker_colors: { '1' => '#DC2626', '2' => '#00ff00', '3' => 'kaputt' }
    }
    assert_redirected_to '/admin/branding'

    assert_equal '#1d4ed8', RedmineBranding::Colors.primary
    assert_equal '#b91c1c', RedmineBranding::Colors.link
    # 2 ohne Haken, 3 ohne gültige Farbe
    assert_equal({ '1' => '#dc2626' }, RedmineBranding::Colors.trackers)
  end

  def test_ohne_haken_gilt_die_farbe_des_themes
    RedmineBranding::Settings.write('primary_color' => '#1d4ed8', 'link_color' => '#b91c1c',
                                    'tracker_colors' => { '1' => '#dc2626' })
    log_user('admin', 'admin')
    post '/admin/branding/colors', params: { primary_enabled: '0', primary_color: '#1d4ed8',
                                             link_enabled: '0', link_color: '#b91c1c' }

    assert_nil RedmineBranding::Colors.primary
    assert_nil RedmineBranding::Colors.link
    assert_empty RedmineBranding::Colors.trackers
  end

  def test_farben_lassen_logo_und_optionen_unberuehrt
    store_branding('logo')
    RedmineBranding::Settings.write('login_logo' => '0')
    log_user('admin', 'admin')
    post '/admin/branding/colors', params: { primary_enabled: '1', primary_color: '#1d4ed8' }

    assert RedmineBranding::Asset.new('logo').current
    assert_not RedmineBranding::Settings.login_logo?
  end

  def test_ohne_adminrechte_keine_farben
    log_user('jsmith', 'jsmith')
    post '/admin/branding/colors', params: { primary_enabled: '1', primary_color: '#1d4ed8' }
    assert_response :forbidden
    assert_nil RedmineBranding::Colors.primary
  end
end
