//
//  ImageProcessing.swift
//  timely
//

import UIKit

enum ImageProcessing {
    /// Crops the image to a centered square and downsizes it so it stays
    /// small enough to send to the watch. Returns JPEG data.
    static func squareThumbnail(from data: Data, side: CGFloat = 300, quality: CGFloat = 0.75) -> Data? {
        guard let image = UIImage(data: data) else { return nil }

        let shortest = min(image.size.width, image.size.height)
        guard shortest > 0 else { return nil }

        // Scale so the shortest edge fills the square, then center it.
        let scale = side / shortest
        let drawSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let origin = CGPoint(x: (side - drawSize.width) / 2, y: (side - drawSize.height) / 2)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format)
        return renderer.jpegData(withCompressionQuality: quality) { _ in
            image.draw(in: CGRect(origin: origin, size: drawSize))
        }
    }
}
