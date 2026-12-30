# Swiss News Watch App

A native watchOS app that aggregates and displays news from major Swiss news sources directly on your Apple Watch. Stay informed with the latest headlines, sports, culture, and knowledge articles from 28 sources in German, French, Italian, and English.

## Features

- 📰 **Multiple News Sources**: 28 national and regional sources, from NZZ and SRF to RTS, RSI, and Swissinfo
- 🗞️ **All Headlines**: One list with the latest articles of all your sources, newest first
- 🏷️ **Categorized Content**: Browse news organized by News, Sports, Culture, and Knowledge
- 🌍 **Multi-language Support**: Available in German, English, French, and Italian
- ⏰ **Time-based Filtering**: Filter articles by time period (24h, 48h, 72h, or no limit)
- 📱 **Native watchOS Experience**: Built with SwiftUI for a smooth, native Apple Watch experience
- 🚀 **Quick Start**: Pick your languages and sources in two steps; categories start with sensible defaults
- 🔄 **Offline Reading**: Once the headlines are in, article texts are saved one after the other while the app is open, so you can read them without a connection. Images are only loaded when shown, and stay available offline afterwards. Without a connection the app notices within seconds, stops loading and shows when the articles were last updated
- ✅ **Read Status Tracking**: Keep track of which articles you've already read

## News Sources

- **German**: NZZ, SRF, 20 Minuten, Blick, Watson, Tages-Anzeiger\*, cash, Swissinfo
- **German, regional**: Der Bund\*, Berner Zeitung\*, Basler Zeitung\*, Luzerner Zeitung\*, Aargauer Zeitung\*, St. Galler Tagblatt\*, Südostschweiz\*
- **French**: RTS, Le Temps\*, 20 minutes, Blick, Swissinfo
- **French, regional**: 24 heures\*, Tribune de Genève\*
- **Italian**: RSI, Tio, laRegione\*, Swissinfo
- **English**: Swissinfo, The Local\*

\* Many articles are for subscribers only. The app then shows the headline and summary.

## Requirements

- watchOS 11.2 or later
- Xcode 16.2 or later
- Swift 5.0+

## Installation

1. Clone the repository
2. Open `Swiss News.xcodeproj` in Xcode
3. Build and run on your Apple Watch or simulator

## License

See [LICENSE](LICENSE) file for details.
