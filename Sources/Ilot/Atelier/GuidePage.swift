import AppKit
import IlotCore
import SwiftUI

/// Un guide : son titre en signature, ce qu’il apprend, puis ses blocs à une largeur de lecture, et le guide suivant.
struct GuidePage: View {
  let state: AtelierState
  let guide: Guide

  var body: some View {
    PageScaffold {
      VStack(alignment: .leading, spacing: Space.l) {
        header
        ForEach(guide.blocks.indices, id: \.self) { index in
          GuideBlockView(state: state, block: guide.blocks[index])
        }
        if let next = guide.next.map(Guide.guide) {
          Divider().padding(.top, Space.s)
          NavigationLink(value: next.id) {
            HStack(spacing: Space.m) {
              VStack(alignment: .leading, spacing: 2) {
                Text(GuideText.next)
                  .font(Typo.legend)
                  .foregroundStyle(Tone.secondary)
                Text(next.title)
                  .font(Typo.rowTitle)
                  .foregroundStyle(Tone.primary)
              }
              Spacer(minLength: Space.m)
              Image(systemName: "arrow.right")
                .foregroundStyle(Tone.secondary)
                .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
          }
          .buttonStyle(CardPressStyle())
          .accessibilityLabel(GuideText.next + " : " + next.title)
        }
      }
      .frame(maxWidth: GuideMetrics.readingWidth, alignment: .leading)
    }
    .navigationTitle(guide.title)
    .navigationSubtitle(GuideText.position(guide))
    .toolbar { SeanceToolbar(state: state) }
  }

  private var header: some View {
    HStack(alignment: .top, spacing: Space.m) {
      GuideSymbol(symbol: guide.symbol, size: 40)
      VStack(alignment: .leading, spacing: Space.xs) {
        Text(guide.title)
          .font(Typo.signature)
          .accessibilityAddTraits(.isHeader)
        Text(guide.summary)
          .font(Typo.body)
          .foregroundStyle(Tone.secondary)
          .fixedSize(horizontal: false, vertical: true)
        Text(GuideText.readingTime(minutes: guide.readingMinutes))
          .font(Typo.legend)
          .monospacedDigit()
          .foregroundStyle(Tone.secondary)
      }
    }
    .padding(.bottom, Space.xs)
  }
}

/// Un bloc de guide, tel que `GuideBlock` le décrit.
struct GuideBlockView: View {
  let state: AtelierState
  let block: GuideBlock

  var body: some View {
    switch block {
    case .text(let text):
      Text(text)
        .font(Typo.body)
        .foregroundStyle(Tone.primary)
        .lineSpacing(3)
        .fixedSize(horizontal: false, vertical: true)
    case .heading(let text):
      Text(text)
        .font(Typo.section)
        .foregroundStyle(Tone.primary)
        .padding(.top, Space.s)
        .accessibilityAddTraits(.isHeader)
    case .steps(let steps):
      StepsView(steps: steps)
    case .terms(let terms):
      TermsView(terms: terms)
    case .tip(let text):
      TipView(text: text)
    case .figure(let figure):
      GuideFigureView(figure: figure)
    case .example(let title, let markdown):
      ExampleView(title: title, markdown: markdown)
    case .link(let link):
      GuideLinkButton(state: state, link: link, prominent: true)
    }
  }
}

/// Des gestes numérotés : le numéro dans une pastille neutre, le texte à côté.
private struct StepsView: View {
  let steps: [String]

  var body: some View {
    VStack(alignment: .leading, spacing: Space.m) {
      ForEach(steps.indices, id: \.self) { index in
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
          Text("\(index + 1)")
            .font(Typo.legend.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(Tone.primary)
            .frame(width: 20, height: 20)
            .background(Circle().fill(Tone.track))
            .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 }
            .accessibilityHidden(true)
          Text(steps[index])
            .font(Typo.body)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel("\(index + 1). " + steps[index])
        }
      }
    }
  }
}

/// Des mots et leur sens : le mot en gras (ou en monospace pour un morceau de fichier), le sens en dessous.
private struct TermsView: View {
  let terms: [GuideTerm]

  var body: some View {
    VStack(alignment: .leading, spacing: Space.m) {
      ForEach(terms.indices, id: \.self) { index in
        let term = terms[index]
        VStack(alignment: .leading, spacing: 2) {
          Text(term.term)
            .font(term.isCode ? Typo.mono.weight(.medium) : Typo.rowTitle)
            .foregroundStyle(Tone.primary)
          Text(term.meaning)
            .font(Typo.secondary)
            .foregroundStyle(Tone.secondary)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, Space.m)
        .overlay(alignment: .leading) {
          Capsule().fill(Tone.track).frame(width: 2).accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
      }
    }
  }
}

/// L’idée à garder, dans un panneau.
private struct TipView: View {
  let text: String

  var body: some View {
    HStack(alignment: .top, spacing: Space.m) {
      Image(systemName: "lightbulb")
        .font(Typo.body)
        .foregroundStyle(Tone.secondary)
        .frame(width: 20)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: Space.xs) {
        Text(GuideText.tip)
          .font(Typo.label)
          .foregroundStyle(Tone.secondary)
        Text(text)
          .font(Typo.body)
          .lineSpacing(2)
          .fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: 0)
    }
    .panel()
    .accessibilityElement(children: .combine)
  }
}

/// Un fichier d’exemple : son nom, son texte en monospace (sélectionnable), et de quoi le copier.
private struct ExampleView: View {
  let title: String
  let markdown: String
  @State private var copied = false

  var body: some View {
    VStack(alignment: .leading, spacing: Space.m) {
      HStack(spacing: Space.s) {
        Image(systemName: "doc.text")
          .foregroundStyle(Tone.secondary)
          .accessibilityHidden(true)
        Text(title)
          .font(Typo.mono.weight(.medium))
        Spacer(minLength: Space.s)
        Button {
          NSPasteboard.general.clearContents()
          NSPasteboard.general.setString(markdown, forType: .string)
          copied = true
          Task {
            try? await Task.sleep(for: .seconds(2))
            copied = false
          }
        } label: {
          Label(copied ? GuideText.copied : GuideText.copyExample, systemImage: copied ? "checkmark" : "doc.on.doc")
            .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.borderless)
      }
      Divider()
      Text(markdown)
        .font(Typo.mono)
        .foregroundStyle(Tone.primary)
        .lineSpacing(3)
        .textSelection(.enabled)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .panel()
  }
}
