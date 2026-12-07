# frozen_string_literal: true

module RedmineBranding
  # Farben: Primärfarbe (Buttons, ausgewählte Reiter, aktuelle Seite beim
  # Blättern, Checkboxen …),
  # Linkfarbe und je Tracker eine Farbe (Tracker-Spalte in Listen als
  # Plakette).
  #
  # Gespeichert in Setting.plugin_redmine_branding:
  #   'primary_color'  => '#1d4ed8' oder '' (Farbe des Themes)
  #   'link_color'     => '#1d4ed8' oder '' (Farbe des Themes)
  #   'tracker_colors' => { '1' => '#dc2626', … }  nur Tracker mit Farbe
  #
  # Ausgegeben als CSS-Variablen im Kopf jeder Seite (siehe Hooks):
  #   :root { --branding-primary; --branding-primary-hover; --branding-primary-text;
  #           --branding-primary-check; --branding-primary-dash }
  #   :root { --branding-link; --branding-link-hover }
  #   .branding-tracker.tracker-<id> { --branding-tracker; --branding-tracker-text }
  # Textfarben (weiß oder fast schwarz) ergeben sich aus dem Kontrast.
  module Colors
    HEX = /\A#\h{6}\z/
    LIGHT_TEXT = '#ffffff'
    DARK_TEXT = '#0a0a0a'

    # Haken und Strich für Checkboxen (Tabler Icons, MIT)
    CHECK = "<path d='M5 12l5 5l10 -10'/>"
    DASH = "<path d='M5 12h14'/>"

    module_function

    def normalize(value)
      value = value.to_s.strip.downcase
      value.match?(HEX) ? value : nil
    end

    def primary
      normalize(Settings.read['primary_color'])
    end

    def link
      normalize(Settings.read['link_color'])
    end

    def trackers
      value = Settings.read['tracker_colors']
      return {} unless value.is_a?(Hash)

      value.each_with_object({}) do |(id, color), result|
        color = normalize(color)
        result[id.to_s] = color if color && id.to_s.match?(/\A\d+\z/)
      end
    end

    def tracker(id)
      trackers[id.to_s]
    end

    def any?
      primary.present? || link.present? || trackers.any?
    end

    # Lesbare Textfarbe auf der Fläche: die mit dem höheren Kontrast
    def text_on(color)
      contrast(color, LIGHT_TEXT) >= contrast(color, DARK_TEXT) ? LIGHT_TEXT : DARK_TEXT
    end

    # Hover: dunkle Farben heller, helle Farben dunkler
    def hover(color)
      if luminance(color) < 0.5
        mix(color, LIGHT_TEXT, 0.25)
      else
        mix(color, '#000000', 0.15)
      end
    end

    # CSS für den Kopf jeder Seite; leer, wenn keine Farbe gesetzt ist.
    # Themes, die die Farben selbst verwenden, setzen
    # data-branding-colors="theme" an <html>; die Grunddarstellung von
    # Primär- und Linkfarbe gilt dann nicht.
    def css
      rules = []

      if (color = primary)
        text = text_on(color)
        rules << ":root { --branding-primary: #{color}; --branding-primary-hover: #{hover(color)}; " \
                 "--branding-primary-text: #{text}; " \
                 "--branding-primary-check: #{icon(CHECK, text)}; --branding-primary-dash: #{icon(DASH, text)}; }"
        rules << fallback_primary_css
      end

      if (color = link)
        rules << ":root { --branding-link: #{color}; --branding-link-hover: #{hover(color)}; }"
        rules << fallback_link_css
      end

      trackers.each do |id, color|
        rules << ".branding-tracker.tracker-#{id} { --branding-tracker: #{color}; " \
                 "--branding-tracker-text: #{text_on(color)}; }"
      end

      rules.join("\n")
    end

    # Grunddarstellung für Themes ohne eigene Unterstützung. Checkboxen,
    # Radios, Schieberegler und Fortschrittsbalken über accent-color.
    def fallback_primary_css
      scope = 'html:not([data-branding-colors="theme"])'
      <<~CSS.strip
        #{scope} input[type="submit"]:not([name="continue"]),
        #{scope} button[type="submit"] {
          color: var(--branding-primary-text); background: var(--branding-primary); border-color: var(--branding-primary);
        }
        #{scope} input[type="submit"]:not([name="continue"]):hover,
        #{scope} button[type="submit"]:hover {
          background: var(--branding-primary-hover); border-color: var(--branding-primary-hover);
        }
        #{scope} #main-menu li a.selected,
        #{scope} .tabs ul li a.selected,
        #{scope} .pagination ul.pages li.current {
          color: var(--branding-primary-text); background: var(--branding-primary);
        }
        #{scope} { accent-color: var(--branding-primary); }
      CSS
    end

    # Links: Spezifität wie Redmines a:link (Bereich in :where()), damit
    # Menüs, Reiter und Buttons ihre eigene Farbe behalten
    def fallback_link_css
      scope = ':where(html:not([data-branding-colors="theme"]))'
      <<~CSS.strip
        #{scope} a:link, #{scope} a:visited { color: var(--branding-link); }
        #{scope} a:hover, #{scope} a:active { color: var(--branding-link-hover); }
      CSS
    end

    # SVG als url() in der Textfarbe – für Themes, die Checkboxen selbst
    # zeichnen (appearance: none); ein Hintergrundbild kann die Farbe nicht
    # aus einer CSS-Variablen übernehmen
    def icon(path, stroke)
      svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='#{stroke}' " \
            "stroke-width='3' stroke-linecap='round' stroke-linejoin='round'>#{path}</svg>"
      %(url("data:image/svg+xml,#{ERB::Util.url_encode(svg)}"))
    end

    def rgb(color)
      color.delete('#').scan(/../).map { |part| part.to_i(16) }
    end

    def mix(color, other, amount)
      mixed = rgb(color).zip(rgb(other)).map { |a, b| (a + ((b - a) * amount)).round }
      format('#%02x%02x%02x', *mixed)
    end

    # Relative Leuchtdichte nach WCAG 2
    def luminance(color)
      r, g, b = rgb(color).map do |channel|
        c = channel / 255.0
        c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055)**2.4
      end
      (0.2126 * r) + (0.7152 * g) + (0.0722 * b)
    end

    def contrast(color, other)
      a, b = [luminance(color), luminance(other)].sort.reverse
      (a + 0.05) / (b + 0.05)
    end
  end
end
