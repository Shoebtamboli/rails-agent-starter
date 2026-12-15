# Shows any agent's result readably: a list of objects as a table, a list of words as a list,
# an object as labelled sections, and text as text. Everything is escaped.
module AgentsHelper
  def agent_value(value)
    case value
    when Hash then agent_sections(value)
    when Array then agent_list(value)
    when nil, "" then tag.p("—", class: "text-sm text-neutral-400")
    else tag.p(value.to_s, class: "whitespace-pre-wrap text-sm")
    end
  end

  private

  def agent_sections(hash)
    tag.div(class: "space-y-4") do
      safe_join(hash.map { |key, value| tag.section { tag.h3(key.to_s.humanize, class: "mb-1 text-xs font-medium text-neutral-500") + agent_value(value) } })
    end
  end

  def agent_list(items)
    return tag.p("None", class: "text-sm text-neutral-400") if items.empty?
    return agent_table(items) if items.all?(Hash)

    tag.ul(class: "list-disc space-y-0.5 pl-5 text-sm") { safe_join(items.map { |item| tag.li(item.to_s) }) }
  end

  def agent_table(rows)
    columns = rows.flat_map(&:keys).uniq
    tag.div(class: "overflow-x-auto rounded-xl border border-neutral-200 dark:border-neutral-700") do
      tag.table(class: "w-full text-left text-sm") do
        tag.thead(class: "bg-neutral-50 text-xs text-neutral-500 dark:bg-neutral-900") { tag.tr { safe_join(columns.map { |column| tag.th(column.to_s.humanize, class: "px-3 py-2 font-medium") }) } } +
          tag.tbody(class: "divide-y divide-neutral-200 dark:divide-neutral-700") do
            safe_join(rows.map { |row| tag.tr { safe_join(columns.map { |column| tag.td(row[column].is_a?(String) ? row[column].presence || "—" : row[column].to_json, class: "px-3 py-2 align-top") }) } })
          end
      end
    end
  end
end
