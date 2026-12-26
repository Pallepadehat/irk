<img src="docs/logo.svg" alt="irk" width="220">

Get the Bluetooth key (IRK) of your iPhone, iPad or Apple Watch, so Home Assistant can tell when you're home.

**[Read the docs](https://pallepadehat.github.io/irk/)**

## Get your key

Run this in Terminal on your Mac:

```sh
curl -fsSL https://raw.githubusercontent.com/Pallepadehat/irk/main/run.sh | sh
```

1. Pick your device.
2. Approve the macOS password prompt.
3. Press Return to copy the key.
4. In Home Assistant, add the **Private BLE Device** integration and paste it.

![Picking a device from the list in irk](docs/pick.png)

Nothing gets installed. You need macOS 13 or later.

## Help

- [My device isn't listed](https://pallepadehat.github.io/irk/#icloud)
- [Something went wrong](https://pallepadehat.github.io/irk/#problems)
- [Install it and use it in scripts](https://pallepadehat.github.io/irk/#commands)
- [Privacy and safety](https://pallepadehat.github.io/irk/#privacy)

## Contributing

Bug reports and pull requests are welcome. Run the tests with `make test`.

## License

[MIT](LICENSE)
