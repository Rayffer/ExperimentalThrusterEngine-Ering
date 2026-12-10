# Experimental Thruster Engine-ering

With Space Age, a new frontier of exploration opens up, and with it, a myriad of possibilities. As you discover new worlds and materials, you begin to notice possibilities you hadn't considered before. You meddle a little bit here and there and find out that thrusters actually accept modifications. Pretty cool, right?

You immediately come up with ideas to strengthen, streamline or improve their performance and are eager to put them to the test.

Research specialized thruster subsystems, install them and find out which thruster best suits a given purpose for your platforms. Every combination comes with its own strengths and trade-offs, so experimentation is encouraged and safety is guaranteed (or is it?).

**AI disclosure and community artwork**

I developed this mod with the help of AI, from code to sprites. The custom sprites are AI-assisted artwork, so if you happen to like the mod and would like to contribute your own artwork, from item and technology sprites to complete thruster modifications, you are more than welcome to do so.

Just open a [pull request here](https://github.com/Rayffer/Experimental-Thruster-Engine-Ering).

## Features

- **Specialized planetary subsystems:** Each planet contributes a subsystem with its own production chain and associated research.
- **Experimental synergies:** Combine planetary subsystems and discover unexpected interactions between them.
- **Promethean subsystem:** Advanced technology that amplifies synergy effects while also improving thruster performance.
- **Engineering bench:** Configure your thrusters and see how components modify their attributes and performance (Ctrl + E).
- **Thruster Design Library:** As you discover more and more designs, they become available here for quick construction (Ctrl + Shift + E).
- **Propulsion analysis:** Compare thruster designs, explore their performance curves and experiment with different configurations.
- **Native construction selection:** Previously discovered, researched designs are available through the native construction menu, Configuration Catalog, smart pipette and quickbar. Building a design still requires a base thruster and matching-quality subsystems.
- **Quality support:** Higher-quality thrusters require matching-quality subsystems. Be prepared to set up some large production chains!
- **Blueprint support:** Blueprint and smart pipette support make the mod easier to use. Both have been tested fairly extensively, although some edge cases may remain.
- **Installation queue:** To keep the UPS impact of construction under control, an internal queue manages how thrusters are upgraded. Available through the platform hub interface, it shows which components are missing and which thrusters are awaiting installation.
- **In-game notifications:** Building modified thrusters can generate quite a few notifications, so customization options are available.
- **In-game documentation:** Tips and Tricks entries, just in case you forget something.
- **Localization:** English and Spanish.

## Getting started

- Research and manufacture a planetary subsystem.
- Hover over a placed thruster and press **Ctrl + E** to open the engineering bench. Select the components and apply your experimental design to the thruster.
- The platform hub supplies the required components. If any are missing, the thruster will remain disabled until they become available.
  - Any thruster waiting for components displays a clock icon above it.

## Propulsion Analysis

So you've discovered a bunch of thruster designs, but which one is actually better for your platform? Well, that depends. More thrust is nice, but burning through your entire fuel supply halfway to Aquilo might not be such a great idea.

Open the Thruster Design Library (Ctrl + Shift + E) and head over to the **Propulsion Analysis** tab. Here you can:

- Compare up to four thruster designs, including thrusters from other mods.
- Experiment with different propellant fill levels and thruster qualities.
- Compare designs and sets of thrusters under equal propellant consumption or equal thrust.
- Find out where each thruster delivers its maximum thrust and how much propellant it needs.

Interactive performance graphs should help you make sense of all those numbers.

## Requirements and compatibility

- Factorio 2.1.26 or newer (2.1 series).
- Space Age.
- Native interoperability with [Thruster Efficiency Reader](https://mods.factorio.com/mod/thruster-efficiency-reader) verified.
- Tested alongside multiple other thruster mods.
- **Multiplayer has not been tested.** If you use ETE in multiplayer, please share your experience and report any issues, especially desyncs or simultaneous engineering actions.
- Requires `experimental-thruster-engine-ering-assets` and `experimental-thruster-engine-ering-assets-r3` (versions specified in `mod/info.json`). The in-game mod manager resolves both dependencies automatically. For manual installation, place all three ZIPs in the mods directory. Code-only releases may reuse both graphics packages.
- Compatible with Thruster Force Control: its startup force multiplier is applied to all engineered thrusters. Other mods that change thruster performance late in the loading process may need a compatibility adjustment.

Bug reports, balance feedback and artistic contributions are welcome. Please include the Factorio version, all ETE package versions, active mods and reproduction steps in [issue reports](https://github.com/Rayffer/Experimental-Thruster-Engine-Ering/issues).

See the FAQ and development instructions in the [repository](https://github.com/Rayffer/Experimental-Thruster-Engine-Ering).

*Some discoveries are better made in the workshop than in a changelog.*

## License

The original mod code and documentation are available under the [MIT License](LICENSE), to the extent the author holds the necessary rights. Factorio and Space Age assets, their derivatives, and other third-party material are excluded from this grant and remain subject to their respective terms. See [Third-party notices](THIRD_PARTY_NOTICES.md).
