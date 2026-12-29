import Foundation

/* the app's own releases, newest first, by the version in the app store. the web app has a list of its own. a picture is a file on the website, new-<version>-<theme>.webp; one that starts with * has a clip too */
struct Release {
    let version, date, title: String
    var picture: String? = nil
    var new: [String] = [], better: [String] = [], fixed: [String] = []

    static let all: [Release] = [
        Release(version: "1.0", date: "", title: "Welle on iPhone", // the date goes in with the day it's out
                new: ["Thousands of live stations on a map, and one scale to tune them", "Browse by genre, mood, era, topic, language and country, or mix them", "Plays in the background, with the song on the lock screen", "Keep My stations the same on your other devices, encrypted and with no account"])
    ]
}
