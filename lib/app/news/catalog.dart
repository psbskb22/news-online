import 'package:news_online/app/news/news_source.dart';
import 'package:news_online/app/news/topic.dart';

// The sources News Online reads. Every feed is a publisher's free public
// RSS or Atom feed: no account and no key. Checked on 2026-12-09.
//
// Only some publishers let web pages read their feeds from another site
// (CORS); those are marked browserReadable and are the ones the web build
// shows. The Android app reads them all.

const _nyt = 'https://rss.nytimes.com/services/xml/rss/nyt';
const _dw = 'https://rss.dw.com/rdf';
const _wired = 'https://www.wired.com/feed';
const _fox = 'https://moxie.foxnews.com/google-publisher';
const _news18 = 'https://www.news18.com/commonfeeds/v1/eng/rss';
const _firstpost = 'https://www.firstpost.com/commonfeeds/v1/mfp/rss';
const _bbc = 'https://feeds.bbci.co.uk';
const _guardian = 'https://www.theguardian.com';
const _hindu = 'https://www.thehindu.com';
const _toi = 'https://timesofindia.indiatimes.com';
const _ndtv = 'https://feeds.feedburner.com';

/// BBC thumbnails are 240 pixels wide; its image server has bigger ones at
/// the same address with another width.
String upgradeBbcImage(String url) =>
    url.replaceFirst(RegExp(r'/standard/\d+/'), '/standard/800/');

/// Every source, in the order they're tried for a topic.
const List<NewsSource> newsSources = [
  NewsSource(
    id: 'bbc',
    name: 'BBC News',
    homepage: 'https://www.bbc.com/news',
    color: 0xFFB80000,
    upgradeImage: upgradeBbcImage,
    feeds: {
      Topic.top: '$_bbc/news/rss.xml',
      Topic.world: '$_bbc/news/world/rss.xml',
      Topic.india: '$_bbc/news/world/asia/india/rss.xml',
      Topic.business: '$_bbc/news/business/rss.xml',
      Topic.technology: '$_bbc/news/technology/rss.xml',
      Topic.science: '$_bbc/news/science_and_environment/rss.xml',
      Topic.health: '$_bbc/news/health/rss.xml',
      Topic.sports: '$_bbc/sport/rss.xml',
      Topic.entertainment: '$_bbc/news/entertainment_and_arts/rss.xml',
    },
  ),
  NewsSource(
    id: 'nyt',
    name: 'The New York Times',
    homepage: 'https://www.nytimes.com',
    color: 0xFF222222,
    browserReadable: true,
    feeds: {
      Topic.top: '$_nyt/HomePage.xml',
      Topic.world: '$_nyt/World.xml',
      Topic.business: '$_nyt/Business.xml',
      Topic.technology: '$_nyt/Technology.xml',
      Topic.science: '$_nyt/Science.xml',
      Topic.health: '$_nyt/Health.xml',
      Topic.sports: '$_nyt/Sports.xml',
      Topic.entertainment: '$_nyt/Arts.xml',
    },
  ),
  NewsSource(
    id: 'the-hindu',
    name: 'The Hindu',
    homepage: 'https://www.thehindu.com',
    color: 0xFF1A3D6D,
    feeds: {
      Topic.top: '$_hindu/feeder/default.rss',
      Topic.india: '$_hindu/news/national/feeder/default.rss',
      Topic.world: '$_hindu/news/international/feeder/default.rss',
      Topic.business: '$_hindu/business/feeder/default.rss',
      Topic.technology: '$_hindu/sci-tech/technology/feeder/default.rss',
      Topic.science: '$_hindu/sci-tech/science/feeder/default.rss',
      Topic.health: '$_hindu/sci-tech/health/feeder/default.rss',
      Topic.sports: '$_hindu/sport/feeder/default.rss',
      Topic.entertainment: '$_hindu/entertainment/feeder/default.rss',
    },
  ),
  NewsSource(
    id: 'guardian',
    name: 'The Guardian',
    homepage: 'https://www.theguardian.com',
    color: 0xFF052962,
    feeds: {
      Topic.top: '$_guardian/international/rss',
      Topic.world: '$_guardian/world/rss',
      Topic.india: '$_guardian/world/india/rss',
      Topic.business: '$_guardian/business/rss',
      Topic.technology: '$_guardian/technology/rss',
      Topic.science: '$_guardian/science/rss',
      Topic.health: '$_guardian/society/health/rss',
      Topic.sports: '$_guardian/sport/rss',
      Topic.entertainment: '$_guardian/culture/rss',
    },
  ),
  NewsSource(
    id: 'firstpost',
    name: 'Firstpost',
    homepage: 'https://www.firstpost.com',
    color: 0xFFD32F2F,
    browserReadable: true,
    feeds: {
      Topic.top: '$_firstpost/home.xml',
      Topic.india: '$_firstpost/india.xml',
      Topic.world: '$_firstpost/world.xml',
      Topic.business: '$_firstpost/business.xml',
      Topic.technology: '$_firstpost/tech.xml',
      Topic.health: '$_firstpost/health.xml',
      Topic.sports: '$_firstpost/sports.xml',
      Topic.entertainment: '$_firstpost/entertainment.xml',
    },
  ),
  NewsSource(
    id: 'dw',
    name: 'DW',
    homepage: 'https://www.dw.com/en',
    color: 0xFF05B2FC,
    browserReadable: true,
    feeds: {
      Topic.top: '$_dw/rss-en-top',
      Topic.world: '$_dw/rss-en-world',
      Topic.business: '$_dw/rss-en-bus',
      Topic.science: '$_dw/rss-en-sci',
      Topic.entertainment: '$_dw/rss-en-cul',
    },
  ),
  NewsSource(
    id: 'times-of-india',
    name: 'The Times of India',
    homepage: 'https://timesofindia.indiatimes.com',
    color: 0xFF8E1B1B,
    feeds: {
      Topic.top: '$_toi/rssfeedstopstories.cms',
      Topic.india: '$_toi/rssfeeds/-2128936835.cms',
      Topic.world: '$_toi/rssfeeds/296589292.cms',
      Topic.business: '$_toi/rssfeeds/1898055.cms',
      Topic.technology: '$_toi/rssfeeds/66949542.cms',
      Topic.science: '$_toi/rssfeeds/-2128672765.cms',
      Topic.health: '$_toi/rssfeeds/3908999.cms',
      Topic.sports: '$_toi/rssfeeds/4719148.cms',
      Topic.entertainment: '$_toi/rssfeeds/1081479906.cms',
    },
  ),
  NewsSource(
    id: 'news18',
    name: 'News18',
    homepage: 'https://www.news18.com',
    color: 0xFFC62828,
    browserReadable: true,
    feeds: {
      Topic.top: '$_news18/latest.xml',
      Topic.india: '$_news18/india.xml',
      Topic.world: '$_news18/world.xml',
      Topic.business: '$_news18/business.xml',
      Topic.technology: '$_news18/tech.xml',
      Topic.sports: '$_news18/sports.xml',
      Topic.entertainment: '$_news18/movies.xml',
    },
  ),
  NewsSource(
    id: 'ndtv',
    name: 'NDTV',
    homepage: 'https://www.ndtv.com',
    color: 0xFFE53935,
    feeds: {
      Topic.top: '$_ndtv/ndtvnews-top-stories',
      Topic.india: '$_ndtv/ndtvnews-india-news',
      Topic.world: '$_ndtv/ndtvnews-world-news',
      Topic.business: '$_ndtv/ndtvprofit-latest',
      Topic.technology: '$_ndtv/gadgets360-latest',
      Topic.sports: '$_ndtv/ndtvsports-latest',
    },
  ),
  NewsSource(
    id: 'al-jazeera',
    name: 'Al Jazeera',
    homepage: 'https://www.aljazeera.com',
    color: 0xFFFA9000,
    feeds: {
      Topic.top: 'https://www.aljazeera.com/xml/rss/all.xml',
      Topic.world: 'https://www.aljazeera.com/xml/rss/all.xml',
    },
  ),
  NewsSource(
    id: 'wired',
    name: 'Wired',
    homepage: 'https://www.wired.com',
    color: 0xFF000000,
    browserReadable: true,
    feeds: {
      Topic.technology: '$_wired/rss',
      Topic.science: '$_wired/category/science/latest/rss',
      Topic.business: '$_wired/category/business/latest/rss',
      Topic.entertainment: '$_wired/category/culture/latest/rss',
    },
  ),
  NewsSource(
    id: 'fox-news',
    name: 'Fox News',
    homepage: 'https://www.foxnews.com',
    color: 0xFF003366,
    browserReadable: true,
    feeds: {
      Topic.top: '$_fox/latest.xml',
      Topic.world: '$_fox/world.xml',
      Topic.technology: '$_fox/tech.xml',
      Topic.science: '$_fox/science.xml',
      Topic.health: '$_fox/health.xml',
      Topic.sports: '$_fox/sports.xml',
      Topic.entertainment: '$_fox/entertainment.xml',
    },
  ),
  NewsSource(
    id: 'the-verge',
    name: 'The Verge',
    homepage: 'https://www.theverge.com',
    color: 0xFF5200FF,
    feeds: {Topic.technology: 'https://www.theverge.com/rss/index.xml'},
  ),
  NewsSource(
    id: 'ars-technica',
    name: 'Ars Technica',
    homepage: 'https://arstechnica.com',
    color: 0xFFFF4E00,
    feeds: {
      Topic.technology: 'https://feeds.arstechnica.com/arstechnica/index',
      Topic.science: 'https://feeds.arstechnica.com/arstechnica/science',
    },
  ),
  NewsSource(
    id: 'sciencedaily',
    name: 'ScienceDaily',
    homepage: 'https://www.sciencedaily.com',
    color: 0xFF1565C0,
    feeds: {
      Topic.science: 'https://www.sciencedaily.com/rss/all.xml',
      Topic.health: 'https://www.sciencedaily.com/rss/health_medicine.xml',
    },
  ),
  NewsSource(
    id: 'nasa',
    name: 'NASA',
    homepage: 'https://www.nasa.gov',
    color: 0xFF0B3D91,
    browserReadable: true,
    feeds: {Topic.science: 'https://www.nasa.gov/feed/'},
  ),
];

/// The source with [id], if there is one.
NewsSource? sourceById(String id) {
  for (final source in newsSources) {
    if (source.id == id) return source;
  }
  return null;
}

/// Google News search, as RSS. Not browser-readable.
Uri googleNewsSearch(String query) => Uri.https(
  'news.google.com',
  '/rss/search',
  {'q': query, 'hl': 'en-IN', 'gl': 'IN', 'ceid': 'IN:en'},
);

/// The source search results are credited to before their publisher is
/// known.
const googleNews = NewsSource(
  id: 'google-news',
  name: 'Google News',
  homepage: 'https://news.google.com',
  color: 0xFF4285F4,
  feeds: {},
);
