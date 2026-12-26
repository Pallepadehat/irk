# irk

Get the Bluetooth Identity Resolving Key (IRK) of your iPhone, Apple Watch or other paired device on a Mac.

iPhones and Apple Watches keep changing their Bluetooth address, so presence tools like [Home Assistant](https://www.home-assistant.io/integrations/private_ble_device/) and [ESPresense](https://espresense.com/apple/) need the device's IRK to recognise it. macOS stores that key, but buries it in a blob of XML in Keychain Access. `irk` digs it out and prints it in the formats those tools accept.

```sh
curl -fsSL https://raw.githubusercontent.com/Pallepadehat/irk/main/run.sh | sh
```

That's it. It runs once from a temporary folder and deletes itself afterwards, so there's nothing to install or clean up. You need macOS 13 or later.

![irk running in a terminal, showing the steps and a decoded example key](docs/irk.png)

## Use

### iPhone and Apple Watch

Your Mac must be signed in to the same iCloud account as the device. Run the command above, then:

1. Keychain Access opens. Select **Local Items** in the sidebar (**iCloud** before macOS 26).
2. Search for `Bluetooth`.
3. Open the record whose account shows `Public` and your device's address. You'll find the address on the device under **Settings > General > About**.
4. Tick **Show password**, then select all of the XML and copy it.

`irk` spots the copied record, prints the key and clears the clipboard.

**Why isn't this fully automatic?** Apple only lets its own signed apps read these iCloud records. No third-party tool can fetch them directly without weakening macOS security, so `irk` handles everything around that step.

### Devices paired directly with this Mac

```sh
# Show paired devices
curl -fsSL https://raw.githubusercontent.com/Pallepadehat/irk/main/run.sh | sh -s -- list

# Read a key by name, part of a name, or address
curl -fsSL https://raw.githubusercontent.com/Pallepadehat/irk/main/run.sh | sh -s -- get "My Watch"
```

macOS may ask for your permission before `irk get` can read the key.

## Which format do I need?

| Tool | Use |
| --- | --- |
| Home Assistant, Private BLE Device | either one |
| ESPresense | hex, as `irk:<hex>` |

The hex key is **not** a plain conversion of the base64 key: its bytes are in reverse order. macOS stores the key back to front, and Home Assistant flips base64 keys itself but takes hex as is. If you converted a key by hand and it never matched, this is probably why.

## Privacy

- `irk` itself makes no network requests and writes nothing to disk. Only [`run.sh`](run.sh) goes online, to download `irk` from this repo's [releases](https://github.com/Pallepadehat/irk/releases). GitHub Actions builds those from the public source.
- In guided mode it checks the clipboard only while waiting, and clears it once it finds a record. Clipboard managers and Universal Clipboard may still keep a copy.
- Treat an IRK like a password. Anyone who has it can recognise your device nearby. Don't post it in an issue.

## Keep it installed

If you use it often or want it in scripts, build it from source. You need Swift 5.9 or later.

```sh
git clone https://github.com/Pallepadehat/irk.git
cd irk
make install PREFIX=~/.local
```

`irk decode [file]` decodes a saved record from a file or stdin. Add `--hex` or `--base64` to print only that key. Piped output is plain text, and `NO_COLOR` turns the styling off.

## Contributing

Bug reports and pull requests are welcome. Run the tests with `make test`.

## License

[MIT](LICENSE)
