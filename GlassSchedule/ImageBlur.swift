import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

enum ImageBlur {
    static func createBlurredBackground(from image: UIImage, blurRadius: CGFloat = 14, darkAlpha: CGFloat = 0.42) -> UIImage {
        let targetSize = CGSize(width: 720, height: 340)

        // 1. Center-crop to target aspect ratio
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let cropped = renderer.image { _ in
            let scale = max(targetSize.width / image.size.width, targetSize.height / image.size.height)
            let drawSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            let origin = CGPoint(x: (targetSize.width - drawSize.width) / 2, y: (targetSize.height - drawSize.height) / 2)
            image.draw(in: CGRect(origin: origin, size: drawSize))
        }

        // 2. Apply CoreImage Gaussian blur with clamped edges
        var blurredImage = cropped
        if let ciInput = CIImage(image: cropped) {
            let context = CIContext(options: nil)
            let clamped = ciInput.clampedToExtent()
            let filter = CIFilter.gaussianBlur()
            filter.inputImage = clamped
            filter.radius = Float(blurRadius)
            if let output = filter.outputImage?.cropped(to: ciInput.extent),
               let cg = context.createCGImage(output, from: ciInput.extent) {
                blurredImage = UIImage(cgImage: cg)
            }
        }

        // 3. Apply subtle dark gradient overlay for crisp text readability
        return renderer.image { ctx in
            blurredImage.draw(in: CGRect(origin: .zero, size: targetSize))
            let colors = [
                UIColor.black.withAlphaComponent(darkAlpha).cgColor,
                UIColor.black.withAlphaComponent(min(darkAlpha + 0.14, 0.72)).cgColor
            ] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                ctx.cgContext.drawLinearGradient(
                    grad,
                    start: .zero,
                    end: CGPoint(x: targetSize.width, y: targetSize.height),
                    options: []
                )
            }
        }
    }

    static func downscaleForAPI(_ image: UIImage, maxDimension: CGFloat = 1400) -> Data? {
        let maxSide = max(image.size.width, image.size.height)
        if maxSide <= maxDimension {
            return image.jpegData(compressionQuality: 0.78)
        }
        let scale = maxDimension / maxSide
        let newSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
        return resized.jpegData(compressionQuality: 0.78)
    }
}
