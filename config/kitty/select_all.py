from kittens.tui.handler import result_handler
from kitty.boss import Boss
from kitty.fast_data_types import EXTEND_CELL


PROMPT_MARK = "❯"


def main(args: list[str]) -> None:
    pass


def _line_cells(screen, y: int) -> list[str]:
    return [(cell["text"] or "") for cell in screen.cpu_cells(y)]


def _line_text(screen, y: int) -> str:
    return "".join(ch or " " for ch in _line_cells(screen, y)).rstrip()


def _apply_sgr(params: str, state: dict[str, bool]) -> None:
    if params == "":
        params = "0"
    parts = params.split(";")
    i = 0
    while i < len(parts):
        part = parts[i]
        if part in ("", "0"):
            state["brblack"] = False
        elif part == "90":
            state["brblack"] = True
        elif part == "39":
            state["brblack"] = False
        elif part in ("38", "48") and i + 1 < len(parts):
            mode = parts[i + 1]
            if mode == "5" and i + 2 < len(parts):
                if part == "38":
                    state["brblack"] = parts[i + 2] in ("8", "90")
                i += 2
            elif mode == "2" and i + 4 < len(parts):
                i += 4
            else:
                i += 1
        i += 1


def _autosuggest_mask(screen, y: int) -> list[bool]:
    """Return per-cell flags for fish autosuggestion text on this line."""
    columns = screen.columns
    mask = [False] * columns
    ansi = screen.line(y).as_ansi() or ""
    cells = _line_cells(screen, y)
    state = {"brblack": False}
    x = 0
    i = 0
    while i < len(ansi) and x < columns:
        ch = ansi[i]
        if ch == "\x1b":
            if i + 1 < len(ansi) and ansi[i + 1] == "]":
                end = ansi.find("\x1b\\", i + 2)
                i = len(ansi) if end < 0 else end + 2
                continue
            if i + 1 < len(ansi) and ansi[i + 1] == "[":
                j = i + 2
                while j < len(ansi) and not ansi[j].isalpha():
                    j += 1
                if j < len(ansi) and ansi[j] == "m":
                    _apply_sgr(ansi[i + 2 : j], state)
                i = j + 1
                continue
            i += 2
            continue

        # Advance one terminal cell, including the spacer cell after a wide char.
        mask[x] = state["brblack"]
        cell = cells[x] if x < len(cells) else ""
        x += 1
        if x < columns and cells[x] == "" and cell:
            mask[x] = state["brblack"]
            x += 1
        i += 1
    return mask


def _find_command_start(screen, prompt_line: int, cursor_y: int) -> tuple[int, int] | None:
    last_y = min(screen.lines - 1, max(cursor_y, prompt_line))
    for y in range(max(prompt_line, 0), last_y + 1):
        cells = _line_cells(screen, y)
        for x, text in enumerate(cells):
            if text == PROMPT_MARK:
                start_x = x + 1
                if start_x < screen.columns and cells[start_x] in ("", " "):
                    start_x += 1
                return start_x, y
    return None


def _command_lines(screen, start_y: int) -> list[int]:
    lines = [start_y]
    y = start_y
    while y + 1 < screen.lines:
        wrapped = bool(screen.line(y).last_char_has_wrapped_flag())
        next_text = _line_text(screen, y + 1)
        if not next_text and not wrapped:
            break
        if next_text.startswith(("┏", "┗")):
            break
        y += 1
        lines.append(y)
    return lines


def _command_end(screen, start_x: int, start_y: int, cursor_x: int, cursor_y: int) -> tuple[int, int] | None:
    last = None
    for y in _command_lines(screen, start_y):
        cells = _line_cells(screen, y)
        suggest = _autosuggest_mask(screen, y)
        x0 = start_x if y == start_y else 0
        for x in range(x0, screen.columns):
            text = cells[x]
            if text in ("", " "):
                continue
            if suggest[x]:
                continue
            last = (x, y)

    if last is None:
        return None

    # Trailing spaces still belong to the typed command.
    end_x, end_y = last
    cells = _line_cells(screen, end_y)
    suggest = _autosuggest_mask(screen, end_y)
    x = end_x + 1
    while x < screen.columns and cells[x] in ("", " ") and not suggest[x]:
        # Only keep spaces that sit before the cursor or inside the command.
        if end_y < cursor_y or (end_y == cursor_y and x < cursor_x):
            end_x = x
            x += 1
            continue
        break
    return end_x, end_y


@result_handler(no_ui=True)
def handle_result(args: list[str], answer: str, target_window_id: int, boss: Boss) -> None:
    window = boss.window_id_map.get(target_window_id)
    if window is None:
        return

    screen = window.screen
    if not screen.cursor_at_prompt():
        return

    if screen.scrolled_by:
        window.scroll_end()

    prompt_line = screen.cursor_prompt_line()
    cursor = screen.cursor
    start = _find_command_start(screen, prompt_line, cursor.y)
    screen.clear_selection()
    if start is None:
        window.refresh()
        return

    start_x, start_y = start
    end = _command_end(screen, start_x, start_y, cursor.x, cursor.y)
    if end is None:
        window.refresh()
        return

    end_x, end_y = end
    screen.start_selection(start_x, start_y, False, EXTEND_CELL, True)
    screen.update_selection(end_x, end_y, False, True)
    window.refresh()
