# frozen_string_literal: true

module RedmineBranding
  # Tracker-Spalte in Listen (Tickets, Zeitaufwand …): Name als Plakette,
  # wenn für den Tracker eine Farbe hinterlegt ist
  #   <span class="branding-tracker tracker-3">Fehler</span>
  # Ohne Farbe bleibt die Zelle unverändert. CSV/PDF sind nicht betroffen.
  module QueriesHelperPatch
    def column_value(column, item, value)
      content = super
      return content unless value.is_a?(Tracker) && column.name.to_s.split('.').last == 'tracker'
      return content unless RedmineBranding::Colors.tracker(value.id)

      content_tag(:span, content, class: "branding-tracker tracker-#{value.id}")
    end
  end
end
