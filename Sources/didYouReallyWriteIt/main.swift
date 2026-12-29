//
//  File.swift
//  didYouReallyWriteIt
//
//  Created by Rodrigo Labrador Serrano on 19/09/2026.
//

import Foundation

// PREPROCESSING
//
// text
// ↓
// normalize
// ↓
// tokenize / content IDs
// ↓
// split content IDs into windows
// ↓
// add special tokens to EACH window
// ↓
// pad each window
// ↓
// create attention mask
//
// MODEL
//
// each window
// ↓
// embeddings
// ↓
// masked pooling
// ↓
// classification
// ↓
// window logits

import MLX
import MLXNN
import MLXOptimizers


@main
struct DidYouReallyWriteIt {
    static func main() async throws {
        let input = "Hello world"

        // Preprocessing
        let preprocessor = Preprocessing(input: input)
        let windows = try await preprocessor.call()

        // Use the first window and a fixed initialization for this experiment.
        guard let window = windows.first else { return }
        MLXRandom.seed(0)
        let classifier = TinyTextClassifier()
        let optimizer = SGD(learningRate: 0.01)
        let tokenIdentifiers = MLXArray(window.tokenIdentifiers)
        let attentionMask = MLXArray(window.attentionMask)
        let targetLabel = MLXArray(1)

        // Set up the gradient function once and reuse it at each step.
        let lossAndGradientMethod = valueAndGrad(model: classifier) {
            (model: TinyTextClassifier, input: MLXArray, target: MLXArray) in
            classifierLoss(
                model: model,
                tokenIdentifiers: input,
                attentionMask: attentionMask,
                targetLabel: target
            )
        }
        // Copy the initial parameters so we can measure the total change.
        let embeddingBefore = classifier.embedding.weight.asData()
        let linearWeightBefore = classifier.classifier.weight.asData()
        let linearBiasBefore = classifier.classifier.bias?.asData()

        let stepCount = 100
        for step in 0..<stepCount {
            let (loss, gradients) = lossAndGradientMethod(classifier, tokenIdentifiers, targetLabel)
            print("Loss after \(step) updates:", loss.item(Float.self))

            optimizer.update(model: classifier, gradients: gradients)
            eval(classifier, optimizer)
        }

        // Read the loss after the last update without computing gradients again.
        let lossAfter = classifierLoss(
            model: classifier,
            tokenIdentifiers: tokenIdentifiers,
            attentionMask: attentionMask,
            targetLabel: targetLabel
        ).item(Float.self)
        print("Loss after \(stepCount) updates:", lossAfter)

        let attendedTokenIDs = zip(window.tokenIdentifiers, window.attentionMask)
            .filter { $0.1 == 1 }
            .map { $0.0 }
        let embeddingChange = classifier.embedding.weight - MLXArray(data: embeddingBefore)
        let rowsChanged = embeddingChange.any(axis: 1).asArray(Bool.self)
        let changedTokenIDs = rowsChanged.indices.filter { rowsChanged[$0] }
        print("Unmasked token IDs:", attendedTokenIDs)
        print("Changed embedding rows:", changedTokenIDs)
        print("Total embedding rows:", rowsChanged.count)

        let linearWeightChange = classifier.classifier.weight - MLXArray(data: linearWeightBefore)
        print("Largest absolute linear weight change:", linearWeightChange.abs().max().item(Float.self))
        if let linearBiasBefore, let bias = classifier.classifier.bias {
            let biasChange = bias - MLXArray(data: linearBiasBefore)
            print("Linear bias changes:", biasChange.asArray(Float.self))
        }
    }

    static func classifierLoss(model: TinyTextClassifier,
                               tokenIdentifiers: MLXArray,
                               attentionMask: MLXArray,
                               targetLabel: MLXArray) -> MLXArray {
        let logits = model(tokenIdentifiers, attentionMask)
        let loss = crossEntropy(logits: logits,
                                targets: targetLabel,
                                reduction: .mean)
        return loss
    }
}
