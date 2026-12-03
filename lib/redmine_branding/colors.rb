# frozen_string_literal: true

module RedmineBranding
  # Farben: Primärfarbe (Buttons, ausgewählte Reiter) und je Tracker eine
  # Farbe (Tracker-Spalte in Listen als Plakette).
  #
  # Gespeichert in Setting.plugin_redmine_branding:
  #   'primary_color'  => '#1d4ed8' oder '' (Farbe des Themes)
  #   'tracker_colors' => { '1' => '#dc2626', … }  nur Tracker mit Farbe
  #
  # Ausgegeben als CSS-Variablen im Kopf jeder Seite (siehe Hooks):
  #   :root { --branding-primary; --branding-primary-hover; --branding-primary-text }
  #   .branding-tracker.tracker-<id> { --branding-tracker; --branding-tracker-text }
  # Textfarben (weiß oder fast schwarz) ergeben sich aus dem Kontrast.
  module Colors
    HEX = /\A#\h{6}\z/
    LIGHT_TEXT = '#ffffff'
    DARK_TEXT = '#0a0a0a'

    module_function

    def normalize(value)
      value = value.to_s.strip.downcase
      value.match?(HEX) ? value : nil
    end

    def primary
      normalize(Settings.read['primary_color'])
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
      primary.present? || trackers.any?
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
    # data-branding-colors="theme" an <html>; die Grunddarstellung der
    # Primärfarbe gilt dann nicht.
    def css
      rules = []

      if (color = primary)
        rules << ":root { --branding-primary: #{color}; --branding-primary-hover: #{hover(color)}; " \
                 "--branding-primary-text: #{text_on(color)}; }"
        rules << fallback_primary_css
      end

      trackers.each do |id, color|
        rules << ".branding-tracker.tracker-#{id} { --branding-tracker: #{color}; " \
                 "--branding-tracker-text: #{text_on(color)}; }"
      end

      rules.join("\n")
    end

    # Grunddarstellung für Themes ohne eigene Unterstützung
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
        #{scope} .tabs ul li a.selected {
          color: var(--branding-primary-text); background: var(--branding-primary);
        }
      CSS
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
