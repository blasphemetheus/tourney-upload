#!/usr/bin/env elixir
# slp_probe.exs — read the trailing UBJSON `metadata` block of Slippi .slp files
# and emit one JSON object per line (JSONL) on stdout.
#
# Why this exists: bin/tourney-upload clusters games by the console-clock
# timestamp in the *filename*, which is enough to pick a session. This probe
# adds the inside-the-file facts the filename can't give: real game length
# (`lastFrame`), the recorded `startAt`, `consoleNick`, and how many players
# the file names. For offline console (nintendont) games the `players` object
# is EMPTY — there are no netplay tags to check — so a player tag cannot
# be verified here; that's expected, not an error. The useful signal is game
# length, which lets us count real games and spot handwarmer/reset stubs.
#
# .slp layout (UBJSON): `{ U raw [$U#l<len><binary game events> U metadata { ... } }`
# We don't parse the game events. We locate the LAST occurrence of the byte
# sequence `55 08 metadata` (U, len=8, "metadata") and parse the object after it.
#
# Usage:  elixir slp_probe.exs FILE...            (prints JSONL, one line per file)
# Output per file: {"file","ok","startAt","lastFrame","lengthSec","consoleNick",
#                   "playedOn","players","error"}
# A file that can't be parsed still prints a line with "ok":false and "error".

defmodule SlpProbe do
  @metadata_key <<0x55, 0x08>> <> "metadata"

  # ---- public: probe one file, return a plain map (never raises) ----
  def probe(path) do
    base = %{"file" => Path.basename(path), "ok" => false}

    with {:ok, bin} <- File.read(path),
         {:ok, obj_bin} <- locate_metadata(bin),
         {:ok, obj, _rest} <- parse_value(obj_bin) do
      last = get_int(obj, "lastFrame")
      players = case Map.get(obj, "players") do
        %{} = m -> map_size(m)
        _ -> 0
      end

      Map.merge(base, %{
        "ok" => true,
        "startAt" => Map.get(obj, "startAt"),
        "lastFrame" => last,
        # Melee frame counter starts at -123; playable length ≈ (lastFrame+123)/60.
        "lengthSec" => if(is_integer(last), do: Float.round((last + 123) / 60.0, 1), else: nil),
        "consoleNick" => Map.get(obj, "consoleNick"),
        "playedOn" => Map.get(obj, "playedOn"),
        "players" => players
      })
    else
      {:error, reason} -> Map.put(base, "error", to_string(reason))
      other -> Map.put(base, "error", "parse: #{inspect(other)}")
    end
  end

  defp get_int(obj, key) do
    case Map.get(obj, key) do
      n when is_integer(n) -> n
      _ -> nil
    end
  end

  # Find the object that follows the LAST `U\x08metadata` marker.
  defp locate_metadata(bin) do
    case last_index(bin, @metadata_key) do
      nil -> {:error, "no metadata block"}
      idx ->
        after_key = binary_part(bin, idx + byte_size(@metadata_key), byte_size(bin) - idx - byte_size(@metadata_key))
        {:ok, after_key}
    end
  end

  # index of the last occurrence of `needle` in `hay`, or nil
  defp last_index(hay, needle) do
    do_last_index(hay, needle, 0, nil)
  end

  defp do_last_index(hay, needle, pos, found) do
    case :binary.match(hay, needle, scope: {pos, byte_size(hay) - pos}) do
      {i, len} -> do_last_index(hay, needle, i + len, i)
      :nomatch -> found
    end
  end

  # ---- minimal UBJSON value parser (only the markers .slp metadata uses) ----
  # returns {:ok, value, rest} | {:error, reason}
  defp parse_value(<<>>), do: {:error, "eof"}
  defp parse_value(<<marker, rest::binary>>), do: parse_typed(marker, rest)

  defp parse_typed(?{, rest), do: parse_object(rest, %{})
  defp parse_typed(?[, rest), do: parse_array(rest, [])
  defp parse_typed(?S, rest), do: parse_string(rest)
  defp parse_typed(?U, <<v, rest::binary>>), do: {:ok, v, rest}
  defp parse_typed(?i, <<v::signed-8, rest::binary>>), do: {:ok, v, rest}
  defp parse_typed(?I, <<v::signed-big-16, rest::binary>>), do: {:ok, v, rest}
  defp parse_typed(?l, <<v::signed-big-32, rest::binary>>), do: {:ok, v, rest}
  defp parse_typed(?L, <<v::signed-big-64, rest::binary>>), do: {:ok, v, rest}
  defp parse_typed(?d, <<v::float-big-32, rest::binary>>), do: {:ok, v, rest}
  defp parse_typed(?D, <<v::float-big-64, rest::binary>>), do: {:ok, v, rest}
  defp parse_typed(?T, rest), do: {:ok, true, rest}
  defp parse_typed(?F, rest), do: {:ok, false, rest}
  defp parse_typed(?Z, rest), do: {:ok, nil, rest}
  defp parse_typed(?C, <<c, rest::binary>>), do: {:ok, <<c>>, rest}
  defp parse_typed(m, _), do: {:error, "unsupported marker #{inspect(<<m>>)}"}

  # string = length (a UBJSON int value) then that many bytes
  defp parse_string(bin) do
    with {:ok, len, rest} <- parse_value(bin),
         true <- is_integer(len) and len >= 0 and byte_size(rest) >= len do
      <<s::binary-size(len), rest2::binary>> = rest
      {:ok, s, rest2}
    else
      _ -> {:error, "bad string"}
    end
  end

  # object keys are length-prefixed strings WITHOUT a leading `S` marker.
  defp parse_object(<<?}, rest::binary>>, acc), do: {:ok, acc, rest}
  defp parse_object(bin, acc) do
    with {:ok, key, rest} <- parse_string(bin),
         {:ok, val, rest2} <- parse_value(rest) do
      parse_object(rest2, Map.put(acc, key, val))
    else
      err -> normalize_err(err)
    end
  end

  defp parse_array(<<?], rest::binary>>, acc), do: {:ok, Enum.reverse(acc), rest}
  defp parse_array(bin, acc) do
    with {:ok, val, rest} <- parse_value(bin) do
      parse_array(rest, [val | acc])
    else
      err -> normalize_err(err)
    end
  end

  defp normalize_err({:error, _} = e), do: e
  defp normalize_err(other), do: {:error, inspect(other)}
end

# ---- CLI ----
case System.argv() do
  [] ->
    IO.puts(:stderr, "usage: elixir slp_probe.exs FILE...")
    System.halt(2)

  files ->
    Enum.each(files, fn f ->
      IO.puts(JSON.encode!(SlpProbe.probe(f)))
    end)
end
